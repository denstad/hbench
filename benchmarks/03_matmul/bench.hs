{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits ((.&.))
import Data.Int (Int64)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (callocArray, mallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

runMatmul :: Int -> IO (Int64, Int64)
runMatmul !n = do
  let !nn = n * n
  a <- mallocArray nn :: IO (Ptr Double)
  b <- mallocArray nn :: IO (Ptr Double)
  c <- callocArray nn :: IO (Ptr Double)

  let initRows !i
        | i >= n = return ()
        | otherwise = do
            let !row = i * n
                initCols !j
                  | j >= n = return ()
                  | otherwise = do
                      let !va = (fromIntegral ((i * 131 + j * 17) .&. 1023) - 512.0) / 512.0
                          !vb = (fromIntegral ((i * 37 + j * 97) .&. 1023) - 512.0) / 512.0
                      pokeElemOff a (row + j) va
                      pokeElemOff b (row + j) vb
                      initCols (j + 1)
            initCols 0
            initRows (i + 1)
  initRows 0

  let loopI !i
        | i >= n = return ()
        | otherwise = do
            let !iRow = i * n
                loopK !k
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
            loopI (i + 1)
  loopI 0

  let traceLoop !i !acc
        | i >= n = return acc
        | otherwise = do
            !v <- peekElemOff c (i * n + i)
            traceLoop (i + 1) (acc + v)
  !traceVal <- traceLoop 0 0.0

  let sampleLoop !idx !acc
        | idx >= nn = return acc
        | otherwise = do
            !v <- peekElemOff c idx
            sampleLoop (idx + 7) (acc + v)
  !sampleVal <- sampleLoop 0 0.0

  free a
  free b
  free c

  let !tr = truncate (traceVal * 1000000.0 + (if traceVal < 0.0 then -0.5 else 0.5)) :: Int64
      !sp = truncate (sampleVal * 1000000.0 + (if sampleVal < 0.0 then -0.5 else 0.5)) :: Int64
  return (tr, sp)

main :: IO ()
main = do
  (!tr, !sp) <- runMatmul 512
  putStrLn ("RESULT=" ++ show tr ++ ":" ++ show sp)
