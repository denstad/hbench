{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Control.Concurrent (forkOn)
import Control.Concurrent.MVar (newEmptyMVar, putMVar, takeMVar)
import Data.Bits (unsafeShiftL, unsafeShiftR, (.&.), (.|.), xor)
import Data.Word (Word64, Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (mallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (pokeElemOff)

width, height, maxIter, threads :: Int
width = 4096
height = 4096
maxIter = 256
threads = 16

data WorkerRes = WorkerRes !Word64 !Word64 !Word64

worker :: Int -> Ptr Word8 -> IO WorkerRes
worker !tid !img = do
  let !rowBytes = width `unsafeShiftR` 3
      !invW = 2.0 / fromIntegral width :: Double
      !invH = 2.0 / fromIntegral height :: Double

      iterLoop !cr !ci !zr !zi !it
        | it >= maxIter = it
        | otherwise =
            let !zr2 = zr * zr
                !zi2 = zi * zi
            in if zr2 + zi2 > 4.0
                 then it
                 else iterLoop cr ci (zr2 - zi2 + cr) (2.0 * zr * zi + ci) (it + 1)

      rowLoop !y !inside !totalIters !xorHash
        | y >= height = return $! WorkerRes inside totalIters xorHash
        | otherwise = do
            let !ci = fromIntegral y * invH - 1.0
                !rowOff = y * rowBytes
                !rh0 = 14695981039346656037 `xor` (fromIntegral (y + 1) * 0x9E3779B97F4A7C15) :: Word64
                xLoop !x !byteAcc !rh !ins !its
                  | x >= width = return (rh, ins, its)
                  | otherwise = do
                      let !cr = fromIntegral x * invW - 1.5
                          !it = iterLoop cr ci 0.0 0.0 0
                          !its' = its + fromIntegral it
                          !b0 = byteAcc `unsafeShiftL` 1
                          !b1 = if it == maxIter then b0 .|. 1 else b0
                          !ins' = if it == maxIter then ins + 1 else ins
                      if (x .&. 7) == 7
                        then do
                          pokeElemOff img (rowOff + (x `unsafeShiftR` 3)) b1
                          let !rh' = (rh `xor` fromIntegral b1) * 1099511628211
                          xLoop (x + 1) 0 rh' ins' its'
                        else xLoop (x + 1) b1 rh ins' its'
            (!rhEnd, !ins', !its') <- xLoop 0 0 rh0 inside totalIters
            rowLoop (y + threads) ins' its' (xorHash `xor` rhEnd)

  rowLoop tid 0 0 0

main :: IO ()
main = do
  let !total = (width `unsafeShiftR` 3) * height
  img <- mallocArray total :: IO (Ptr Word8)

  mvars <- mapM (\tid -> do
    mv <- newEmptyMVar
    _ <- forkOn tid (worker tid img >>= \res -> putMVar mv $! res)
    return mv) [0 .. threads - 1]

  let collect [] !ins !its !h = return (ins, its, h)
      collect (mv : rest) !ins !its !h = do
        WorkerRes wi wt wh <- takeMVar mv
        collect rest (ins + wi) (its + wt) (h `xor` wh)

  (!inside, !iters, !hVal) <- collect mvars 0 0 0
  free img
  putStrLn ("RESULT=" ++ show inside ++ ":" ++ show iters ++ ":" ++ show hVal)
