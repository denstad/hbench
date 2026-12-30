{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftL, unsafeShiftR, (.&.), (.|.), xor)
import Data.Word (Word64, Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (callocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

runSieve :: Int -> IO (Word64, Word64)
runSieve !limit = do
  let !maxK = (limit - 1) `unsafeShiftR` 1
      !nbytes = (maxK `unsafeShiftR` 3) + 1
  bits <- callocArray nbytes :: IO (Ptr Word8)
  let markLoop !k = do
        let !p = (k `unsafeShiftL` 1) + 1
        if p * p > limit
          then return ()
          else do
            b <- peekElemOff bits (k `unsafeShiftR` 3)
            if ((b `unsafeShiftR` (k .&. 7)) .&. 1) == 0
              then do
                let !startJ = (p * p - 1) `unsafeShiftR` 1
                    inner !j
                      | j > maxK = return ()
                      | otherwise = do
                          let !idx = j `unsafeShiftR` 3
                              !bit = 1 `unsafeShiftL` (j .&. 7)
                          cur <- peekElemOff bits idx
                          pokeElemOff bits idx (cur .|. bit)
                          inner (j + p)
                inner startJ
              else return ()
            markLoop (k + 1)
  markLoop 1

  let countLoop !k !cnt !xsum
        | k > maxK = return (cnt, xsum)
        | otherwise = do
            b <- peekElemOff bits (k `unsafeShiftR` 3)
            if ((b `unsafeShiftR` (k .&. 7)) .&. 1) == 0
              then do
                let !p = fromIntegral ((k `unsafeShiftL` 1) + 1) :: Word64
                countLoop (k + 1) (cnt + 1) (xsum `xor` p)
              else countLoop (k + 1) cnt xsum
  (!cnt, !xsum) <- countLoop 1 1 2
  free bits
  return (cnt, xsum)

main :: IO ()
main = do
  (!cnt, !xsum) <- runSieve 100000000
  putStrLn ("RESULT=" ++ show cnt ++ ":" ++ show xsum)
