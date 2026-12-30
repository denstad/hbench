{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (complement, rotateR, unsafeShiftL, unsafeShiftR, (.&.), (.|.), xor)
import Data.Char (intToDigit)
import Data.Word (Word32, Word64, Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (advancePtr, copyArray, mallocArray, newArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

kInit :: [Word32]
kInit =
  [ 0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5
  , 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174
  , 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da
  , 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967
  , 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85
  , 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070
  , 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3
  , 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  ]

sha256Compress :: Ptr Word32 -> Ptr Word32 -> Ptr Word32 -> Ptr Word8 -> IO ()
sha256Compress !kTbl !w !hArr !blk = do
  let loadW !i
        | i >= 16 = return ()
        | otherwise = do
            let !off = i `unsafeShiftL` 2
            !b0 <- peekElemOff blk off
            !b1 <- peekElemOff blk (off + 1)
            !b2 <- peekElemOff blk (off + 2)
            !b3 <- peekElemOff blk (off + 3)
            let !word =
                  (fromIntegral b0 `unsafeShiftL` 24)
                    .|. (fromIntegral b1 `unsafeShiftL` 16)
                    .|. (fromIntegral b2 `unsafeShiftL` 8)
                    .|. fromIntegral b3 :: Word32
            pokeElemOff w i word
            loadW (i + 1)
  loadW 0

  let expandW !i
        | i >= 64 = return ()
        | otherwise = do
            !w15 <- peekElemOff w (i - 15)
            !w2 <- peekElemOff w (i - 2)
            !w16 <- peekElemOff w (i - 16)
            !w7 <- peekElemOff w (i - 7)
            let !s0 = rotateR w15 7 `xor` rotateR w15 18 `xor` (w15 `unsafeShiftR` 3)
                !s1 = rotateR w2 17 `xor` rotateR w2 19 `xor` (w2 `unsafeShiftR` 10)
            pokeElemOff w i (w16 + s0 + w7 + s1)
            expandW (i + 1)
  expandW 16

  !h0 <- peekElemOff hArr 0
  !h1 <- peekElemOff hArr 1
  !h2 <- peekElemOff hArr 2
  !h3 <- peekElemOff hArr 3
  !h4 <- peekElemOff hArr 4
  !h5 <- peekElemOff hArr 5
  !h6 <- peekElemOff hArr 6
  !h7 <- peekElemOff hArr 7

  let rounds !i !a !b !c !d !e !f !g !h
        | i >= 64 = do
            pokeElemOff hArr 0 (h0 + a)
            pokeElemOff hArr 1 (h1 + b)
            pokeElemOff hArr 2 (h2 + c)
            pokeElemOff hArr 3 (h3 + d)
            pokeElemOff hArr 4 (h4 + e)
            pokeElemOff hArr 5 (h5 + f)
            pokeElemOff hArr 6 (h6 + g)
            pokeElemOff hArr 7 (h7 + h)
        | otherwise = do
            !ki <- peekElemOff kTbl i
            !wi <- peekElemOff w i
            let !s1 = rotateR e 6 `xor` rotateR e 11 `xor` rotateR e 25
                !ch = (e .&. f) `xor` (complement e .&. g)
                !t1 = h + s1 + ch + ki + wi
                !s0 = rotateR a 2 `xor` rotateR a 13 `xor` rotateR a 22
                !maj = (a .&. b) `xor` (a .&. c) `xor` (b .&. c)
                !t2 = s0 + maj
            rounds (i + 1) (t1 + t2) a b c (d + t1) e f g
  rounds 0 h0 h1 h2 h3 h4 h5 h6 h7

sha256Update :: Ptr Word32 -> Ptr Word32 -> Ptr Word32 -> Ptr Word8 -> Int -> Word64 -> Ptr Word8 -> Int -> IO (Int, Word64)
sha256Update !kTbl !w !hArr !buf !bufLen0 !total0 !dat !len = do
  let !total1 = total0 + fromIntegral len
  (!bufLen1, !off0) <-
    if bufLen0 > 0
      then do
        let !need = 64 - bufLen0
            !takeN = min len need
        copyArray (buf `advancePtr` bufLen0) dat takeN
        let !bl = bufLen0 + takeN
        if bl == 64
          then do
            sha256Compress kTbl w hArr buf
            return (0, takeN)
          else return (bl, takeN)
      else return (0, 0)
  let blockLoop !off
        | off + 64 <= len = do
            sha256Compress kTbl w hArr (dat `advancePtr` off)
            blockLoop (off + 64)
        | otherwise = return off
  !off1 <- blockLoop off0
  if off1 < len
    then do
      let !remN = len - off1
      copyArray (buf `advancePtr` bufLen1) (dat `advancePtr` off1) remN
      return (bufLen1 + remN, total1)
    else return (bufLen1, total1)

hexByte :: Word8 -> String
hexByte !b =
  let !hi = fromIntegral (b `unsafeShiftR` 4)
      !lo = fromIntegral (b .&. 0x0F)
  in [intToDigit hi, intToDigit lo]

main :: IO ()
main = do
  let !chunkLen = 1048576 :: Int
  chunk <- mallocArray chunkLen :: IO (Ptr Word8)
  let fillChunk !i
        | i >= chunkLen = return ()
        | otherwise = do
            let !v = fromIntegral (((i * 31 + 17) `xor` (i `unsafeShiftR` 7)) .&. 0xFF) :: Word8
            pokeElemOff chunk i v
            fillChunk (i + 1)
  fillChunk 0

  kTbl <- newArray kInit
  w <- mallocArray 64 :: IO (Ptr Word32)
  hArr <- newArray [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
  buf <- mallocArray 64 :: IO (Ptr Word8)

  let repLoop !r !bl !tot
        | r >= (128 :: Int) = return (bl, tot)
        | otherwise = do
            (!bl', !tot') <- sha256Update kTbl w hArr buf bl tot chunk chunkLen
            repLoop (r + 1) bl' tot'
  (!bl0, !tot) <- repLoop 0 0 0

  let !bits = tot * 8
  pokeElemOff buf bl0 0x80
  let !bl1 = bl0 + 1
  !bl2 <-
    if bl1 > 56
      then do
        let pad64 !i
              | i >= 64 = return ()
              | otherwise = pokeElemOff buf i 0 >> pad64 (i + 1)
        pad64 bl1
        sha256Compress kTbl w hArr buf
        return 0
      else return bl1
  let pad56 !i
        | i >= 56 = return ()
        | otherwise = pokeElemOff buf i 0 >> pad56 (i + 1)
  pad56 bl2
  let writeBits !i
        | i >= 8 = return ()
        | otherwise = do
            let !b = fromIntegral ((bits `unsafeShiftR` (56 - i * 8)) .&. 0xFF) :: Word8
            pokeElemOff buf (56 + i) b
            writeBits (i + 1)
  writeBits 0
  sha256Compress kTbl w hArr buf

  let collect !i
        | i >= 8 = return ""
        | otherwise = do
            !hv <- peekElemOff hArr i
            rest <- collect (i + 1)
            let !b0 = fromIntegral (hv `unsafeShiftR` 24) :: Word8
                !b1 = fromIntegral (hv `unsafeShiftR` 16) :: Word8
                !b2 = fromIntegral (hv `unsafeShiftR` 8) :: Word8
                !b3 = fromIntegral hv :: Word8
            return (hexByte b0 ++ hexByte b1 ++ hexByte b2 ++ hexByte b3 ++ rest)
  hexStr <- collect 0

  free buf
  free hArr
  free w
  free kTbl
  free chunk
  putStrLn ("RESULT=" ++ hexStr)
