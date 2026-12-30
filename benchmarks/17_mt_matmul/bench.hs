{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Control.Concurrent (forkOn)
import Control.Concurrent.MVar (newEmptyMVar, putMVar, takeMVar)
import Data.Bits ((.&.))
import Data.Int (Int64)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (mallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

matN, threads :: Int
matN = 1024
threads = 16

worker :: Int -> Int -> Ptr Double -> Ptr Double -> Ptr Double -> IO ()
worker !r0 !r1 !a !b !c = rowLoop r0
  where
    !n = matN
    rowLoop !i
      | i >= r1 = return ()
      | otherwise = do
          let !iRow = i * n
              zeroJ !j
                | j >= n = return ()
                | otherwise = pokeElemOff c (iRow + j) 0.0 >> zeroJ (j + 1)
          zeroJ 0
          let loopK !k
                | k >= n = return ()
                | otherwise = do
                    !aik <- peekElemOff a (iRow + k)
                    let !kRow = k * n
                        loopJ !j
                          | j >= n = return ()
                          | otherwise = do
                              !cij <- peekElemOff c (iRow + j)
                              !bkj <- peekElemOff b (kRow + j)
                              pokeElemOff c (iRow + j) (cij + aik * bkj)
                              loopJ (j + 1)
                    loopJ 0
                    loopK (k + 1)
          loopK 0
          rowLoop (i + 1)

main :: IO ()
main = do
  let !n = matN
      !nn = n * n
      !rowsPer = n `quot` threads
  a <- mallocArray nn :: IO (Ptr Double)
  b <- mallocArray nn :: IO (Ptr Double)
  c <- mallocArray nn :: IO (Ptr Double)

  let initRows !i
        | i >= n = return ()
        | otherwise = do
            let !row = i * n
                initCols !j
                  | j >= n = return ()
                  | otherwise = do
                      pokeElemOff a (row + j) ((fromIntegral ((i * 131 + j * 17) .&. 1023) - 512.0) / 512.0)
                      pokeElemOff b (row + j) ((fromIntegral ((i * 37 + j * 97) .&. 1023) - 512.0) / 512.0)
                      initCols (j + 1)
            initCols 0
            initRows (i + 1)
  initRows 0

  mvars <- mapM (\t -> do
    mv <- newEmptyMVar
    let !r0 = t * rowsPer
        !r1 = r0 + rowsPer
    _ <- forkOn t (worker r0 r1 a b c >> putMVar mv ())
    return mv) [0 .. threads - 1]
  mapM_ takeMVar mvars

  let traceLoop !i !acc
        | i >= n = return acc
        | otherwise = peekElemOff c (i * n + i) >>= \v -> traceLoop (i + 1) (acc + v)
  !traceVal <- traceLoop 0 0.0

  let sampleLoop !idx !acc
        | idx >= nn = return acc
        | otherwise = peekElemOff c idx >>= \v -> sampleLoop (idx + 7) (acc + v)
  !sampleVal <- sampleLoop 0 0.0

  free a
  free b
  free c
  let !tr = truncate (traceVal * 1000000.0 + (if traceVal < 0.0 then -0.5 else 0.5)) :: Int64
      !sp = truncate (sampleVal * 1000000.0 + (if sampleVal < 0.0 then -0.5 else 0.5)) :: Int64
  putStrLn ("RESULT=" ++ show tr ++ ":" ++ show sp)
