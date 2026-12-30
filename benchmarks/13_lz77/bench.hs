{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftL, unsafeShiftR, (.&.), (.|.), xor)
import Data.Char (ord)
import Data.Word (Word32, Word64, Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (advancePtr, copyArray, mallocArray, newArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

corpusLen :: Int
corpusLen = 16 * 1024 * 1024

hashSize :: Int
hashSize = 65536

maxDist :: Int
maxDist = 32767

maxMatch :: Int
maxMatch = 131

loadU32Le :: Ptr Word8 -> Int -> IO Word32
loadU32Le !p !off = do
  !b0 <- peekElemOff p off
  !b1 <- peekElemOff p (off + 1)
  !b2 <- peekElemOff p (off + 2)
  !b3 <- peekElemOff p (off + 3)
  return $!
    fromIntegral b0
      .|. (fromIntegral b1 `unsafeShiftL` 8)
      .|. (fromIntegral b2 `unsafeShiftL` 16)
      .|. (fromIntegral b3 `unsafeShiftL` 24)
{-# INLINE loadU32Le #-}

hash4 :: Word32 -> Int
hash4 !v = fromIntegral ((v * 2654435761) `unsafeShiftR` 16)
{-# INLINE hash4 #-}

lz77Compress :: Ptr Word8 -> Int -> Ptr Word8 -> IO Int
lz77Compress !src !n !dst = do
  ht <- mallocArray hashSize :: IO (Ptr Word32)
  let initHt !i
        | i >= hashSize = return ()
        | otherwise = pokeElemOff ht i 0xFFFFFFFF >> initHt (i + 1)
  initHt 0

  let emitLits !litStart !endPos !op
        | litStart >= endPos = return op
        | otherwise = do
            let !chunk = min 128 (endPos - litStart)
            pokeElemOff dst op (fromIntegral (chunk - 1))
            copyArray (dst `advancePtr` (op + 1)) (src `advancePtr` litStart) chunk
            emitLits (litStart + chunk) endPos (op + 1 + chunk)

      mainLoop !ip !op !litStart
        | ip + 4 > n = emitLits litStart n op
        | otherwise = do
            !v4 <- loadU32Le src ip
            let !h = hash4 v4
            !cand32 <- peekElemOff ht h
            pokeElemOff ht h (fromIntegral ip)
            let !cand = fromIntegral cand32 :: Int
            (!bestLen, !bestDist) <-
              if cand32 /= 0xFFFFFFFF && ip > cand && (ip - cand) <= maxDist
                then do
                  let !dist = ip - cand
                      !maxL = min maxMatch (n - ip)
                      scanMatch !mlen
                        | mlen >= maxL = return mlen
                        | otherwise = do
                            !a <- peekElemOff src (cand + mlen)
                            !b <- peekElemOff src (ip + mlen)
                            if a == b then scanMatch (mlen + 1) else return mlen
                  !mlen <- scanMatch 0
                  if mlen >= 4 then return (mlen, dist) else return (0, 0)
                else return (0, 0)

            if bestLen >= 4
              then do
                !op1 <- emitLits litStart ip op
                pokeElemOff dst op1 (fromIntegral (128 + (bestLen - 4)))
                pokeElemOff dst (op1 + 1) (fromIntegral (bestDist .&. 0xFF))
                pokeElemOff dst (op1 + 2) (fromIntegral ((bestDist `unsafeShiftR` 8) .&. 0xFF))
                let !nextIp = ip + bestLen
                    updHt !cur
                      | cur >= nextIp || cur + 4 > n = return ()
                      | otherwise = do
                          !cv <- loadU32Le src cur
                          pokeElemOff ht (hash4 cv) (fromIntegral cur)
                          updHt (cur + 1)
                updHt (ip + 1)
                mainLoop nextIp (op1 + 3) nextIp
              else mainLoop (ip + 1) op litStart

  !opEnd <- mainLoop 0 0 0
  free ht
  return opEnd

lz77Decompress :: Ptr Word8 -> Int -> Ptr Word8 -> IO Int
lz77Decompress !src !compLen !dst = loop 0 0
  where
    loop !ip !op
      | ip >= compLen = return op
      | otherwise = do
          !tag <- peekElemOff src ip
          let !ip1 = ip + 1
          if tag < 128
            then do
              let !len = fromIntegral tag + 1
              copyArray (dst `advancePtr` op) (src `advancePtr` ip1) len
              loop (ip1 + len) (op + len)
            else do
              let !len = fromIntegral (tag - 128) + 4
              !lo <- peekElemOff src ip1
              !hi <- peekElemOff src (ip1 + 1)
              let !dist = fromIntegral lo .|. (fromIntegral hi `unsafeShiftL` 8)
                  !matchPos = op - dist
                  copyMatch !k
                    | k >= len = return ()
                    | otherwise = do
                        !b <- peekElemOff dst (matchPos + k)
                        pokeElemOff dst (op + k) b
                        copyMatch (k + 1)
              copyMatch 0
              loop (ip1 + 2) (op + len)

main :: IO ()
main = do
  src <- mallocArray corpusLen :: IO (Ptr Word8)
  comp <- mallocArray (corpusLen + (corpusLen `unsafeShiftR` 5) + 64) :: IO (Ptr Word8)
  dec <- mallocArray corpusLen :: IO (Ptr Word8)

  let phraseStr = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n"
      !plen = length phraseStr
  phrase <- newArray (map (fromIntegral . ord) phraseStr) :: IO (Ptr Word8)

  let genCorpus !pos !rng
        | pos >= corpusLen = return ()
        | otherwise = do
            let !rng1 = rng + 0x9E3779B97F4A7C15 :: Word64
                !z1 = (rng1 `xor` (rng1 `unsafeShiftR` 30)) * 0xBF58476D1CE4E5B9
                !z2 = (z1 `xor` (z1 `unsafeShiftR` 27)) * 0x94D049BB133111EB
                !z = z2 `xor` (z2 `unsafeShiftR` 31)
            if (z .&. 3) /= 0
              then do
                let !takeN = min plen (corpusLen - pos)
                copyArray (src `advancePtr` pos) phrase takeN
                if takeN > 12
                  then pokeElemOff src (pos + 11) (fromIntegral (48 + ((z `unsafeShiftR` 4) .&. 7)))
                  else return ()
                genCorpus (pos + takeN) rng1
              else do
                let !run0 = 8 + fromIntegral ((z `unsafeShiftR` 8) .&. 15)
                    !runN = min run0 (corpusLen - pos)
                    fillRun !k
                      | k >= runN = return ()
                      | otherwise = do
                          let !b = fromIntegral (((z `unsafeShiftR` ((k .&. 7) `unsafeShiftL` 3)) `xor` fromIntegral (pos + k)) .&. 0xFF) :: Word8
                          pokeElemOff src (pos + k) b
                          fillRun (k + 1)
                fillRun 0
                genCorpus (pos + runN) rng1
  genCorpus 0 0x123456789ABCDEF0

  !compLen <- lz77Compress src corpusLen comp
  !decLen <- lz77Decompress comp compLen dec

  let verify !i
        | i >= corpusLen = return True
        | otherwise = do
            !a <- peekElemOff src i
            !b <- peekElemOff dec i
            if a /= b then return False else verify (i + 1)
  !ok <- if decLen == corpusLen then verify 0 else return False
  if not ok then error "lz77 mismatch" else return ()

  let fnvLoop !i !h
        | i >= corpusLen = return h
        | otherwise = do
            !b <- peekElemOff dec i
            fnvLoop (i + 1) ((h `xor` fromIntegral b) * 1099511628211)
  !hVal <- fnvLoop 0 (14695981039346656037 :: Word64)

  free phrase
  free dec
  free comp
  free src
  putStrLn ("RESULT=" ++ show compLen ++ ":" ++ show hVal)
