{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftL, unsafeShiftR, (.&.), (.|.), xor)
import Data.Word (Word64, Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (callocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

runMandelbrot :: Int -> Int -> Int -> IO (Word64, Word64)
runMandelbrot !w !h !maxIter = do
  let !rowBytes = w `unsafeShiftR` 3
      !total = rowBytes * h
      !invW = 2.0 / fromIntegral w :: Double
      !invH = 2.0 / fromIntegral h :: Double
  img <- callocArray total :: IO (Ptr Word8)

  let iterLoop !cr !ci !zr !zi !it
        | it >= maxIter = it
        | otherwise =
            let !zr2 = zr * zr
                !zi2 = zi * zi
            in if zr2 + zi2 > 4.0
                 then it
                 else iterLoop cr ci (zr2 - zi2 + cr) (2.0 * zr * zi + ci) (it + 1)

      loopY !y !inside
        | y >= h = return inside
        | otherwise = do
            let !ci = fromIntegral y * invH - 1.0
                !rowOff = y * rowBytes
                loopX !x !byteAcc !ins
                  | x >= w = return ins
                  | otherwise = do
                      let !cr = fromIntegral x * invW - 1.5
                          !it = iterLoop cr ci 0.0 0.0 0
                          !b0 = byteAcc `unsafeShiftL` 1
                          !b1 = if it == maxIter then b0 .|. 1 else b0
                          !ins1 = if it == maxIter then ins + 1 else ins
                      if (x .&. 7) == 7
                        then do
                          pokeElemOff img (rowOff + (x `unsafeShiftR` 3)) b1
                          loopX (x + 1) 0 ins1
                        else loopX (x + 1) b1 ins1
            !ins' <- loopX 0 0 inside
            loopY (y + 1) ins'

  !inside <- loopY 0 0

  let hashLoop !i !acc
        | i >= total = return acc
        | otherwise = do
            !b <- peekElemOff img i
            let !acc' = (acc `xor` fromIntegral b) * 1099511628211
            hashLoop (i + 1) acc'
  !hVal <- hashLoop 0 14695981039346656037

  free img
  return (inside, hVal)

main :: IO ()
main = do
  (!inside, !hVal) <- runMandelbrot 2048 2048 256
  putStrLn ("RESULT=" ++ show inside ++ ":" ++ show hVal)
