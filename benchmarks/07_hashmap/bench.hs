{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftR, (.&.), xor)
import Data.Word (Word64, Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (callocArray, mallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

data HashMap = HashMap
  { hmKeys :: !(Ptr Word64)
  , hmVals :: !(Ptr Word64)
  , hmStates :: !(Ptr Word8)
  , hmCap :: !Int
  , hmCount :: !Int
  , hmUsed :: !Int
  }

mix64 :: Word64 -> Word64
mix64 !x0 =
  let !x1 = x0 + 0x9E3779B97F4A7C15
      !x2 = (x1 `xor` (x1 `unsafeShiftR` 30)) * 0xBF58476D1CE4E5B9
      !x3 = (x2 `xor` (x2 `unsafeShiftR` 27)) * 0x94D049BB133111EB
  in x3 `xor` (x3 `unsafeShiftR` 31)
{-# INLINE mix64 #-}

hmAlloc :: Int -> IO HashMap
hmAlloc !cap = do
  ks <- mallocArray cap
  vs <- mallocArray cap
  st <- callocArray cap
  return $! HashMap ks vs st cap 0 0

hmRehash :: HashMap -> Int -> IO HashMap
hmRehash !old !newCap = do
  m0 <- hmAlloc newCap
  let !ok = hmKeys old
      !ov = hmVals old
      !os = hmStates old
      !ocap = hmCap old
      loop !i !m
        | i >= ocap = return m
        | otherwise = do
            !s <- peekElemOff os i
            if s == 1
              then do
                !k <- peekElemOff ok i
                !v <- peekElemOff ov i
                m' <- hmPutNoResize m k v
                loop (i + 1) m'
              else loop (i + 1) m
  m1 <- loop 0 m0
  free ok
  free ov
  free os
  return m1

hmPutNoResize :: HashMap -> Word64 -> Word64 -> IO HashMap
hmPutNoResize !m !key !val = do
  let !ks = hmKeys m
      !vs = hmVals m
      !sts = hmStates m
      !mask = hmCap m - 1
      !idx0 = fromIntegral (mix64 key) .&. mask
      probe !idx !firstTomb = do
        !st <- peekElemOff sts idx
        if st == 0
          then do
            let !target = if firstTomb /= -1 then firstTomb else idx
                !used' = if firstTomb == -1 then hmUsed m + 1 else hmUsed m
            pokeElemOff ks target key
            pokeElemOff vs target val
            pokeElemOff sts target 1
            return $! m { hmCount = hmCount m + 1, hmUsed = used' }
          else
            if st == 1
              then do
                !k <- peekElemOff ks idx
                if k == key
                  then do
                    pokeElemOff vs idx val
                    return m
                  else probe ((idx + 1) .&. mask) firstTomb
              else
                let !ft' = if firstTomb == -1 then idx else firstTomb
                in probe ((idx + 1) .&. mask) ft'
  probe idx0 (-1)
{-# INLINE hmPutNoResize #-}

hmPut :: HashMap -> Word64 -> Word64 -> IO HashMap
hmPut !m !key !val = do
  !m1 <-
    if (hmUsed m + 1) * 10 >= hmCap m * 7
      then do
        let !nextCap = if hmCount m * 2 < hmCap m then hmCap m else hmCap m * 2
        hmRehash m nextCap
      else return m
  hmPutNoResize m1 key val

hmDel :: HashMap -> Word64 -> IO HashMap
hmDel !m !key = do
  let !ks = hmKeys m
      !sts = hmStates m
      !mask = hmCap m - 1
      !idx0 = fromIntegral (mix64 key) .&. mask
      probe !idx = do
        !st <- peekElemOff sts idx
        if st == 0
          then return m
          else
            if st == 1
              then do
                !k <- peekElemOff ks idx
                if k == key
                  then do
                    pokeElemOff sts idx 2
                    return $! m { hmCount = hmCount m - 1 }
                  else probe ((idx + 1) .&. mask)
              else probe ((idx + 1) .&. mask)
  probe idx0

hmGet :: HashMap -> Word64 -> IO (Bool, Word64)
hmGet !m !key = do
  let !ks = hmKeys m
      !vs = hmVals m
      !sts = hmStates m
      !mask = hmCap m - 1
      !idx0 = fromIntegral (mix64 key) .&. mask
      probe !idx = do
        !st <- peekElemOff sts idx
        if st == 0
          then return (False, 0)
          else
            if st == 1
              then do
                !k <- peekElemOff ks idx
                if k == key
                  then do
                    !v <- peekElemOff vs idx
                    return (True, v)
                  else probe ((idx + 1) .&. mask)
              else probe ((idx + 1) .&. mask)
  probe idx0
{-# INLINE hmGet #-}

main :: IO ()
main = do
  m0 <- hmAlloc 16
  let putRange !i !end !m
        | i >= end = return m
        | otherwise = do
            m' <- hmPut m (mix64 (i + 1)) (i * 3 + 7)
            putRange (i + 1) end m'
      delRange !i !end !m
        | i >= end = return m
        | otherwise = do
            m' <- hmDel m (mix64 (i + 1))
            delRange (i + 1) end m'
  m1 <- putRange 0 1500000 m0
  m2 <- delRange 0 500000 m1
  m3 <- putRange 1500000 2000000 m2

  let getRange !i !end !found !vsum
        | i >= end = return (found, vsum)
        | otherwise = do
            (!ok, !v) <- hmGet m3 (mix64 (i + 1))
            if ok
              then getRange (i + 1) end (found + 1) (vsum + v)
              else getRange (i + 1) end found vsum
  (!found, !vsum) <- getRange 0 2000000 (0 :: Word64) (0 :: Word64)

  let !cnt = hmCount m3
  free (hmKeys m3)
  free (hmVals m3)
  free (hmStates m3)
  putStrLn ("RESULT=" ++ show cnt ++ ":" ++ show found ++ ":" ++ show vsum)
