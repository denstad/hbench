{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Control.Concurrent (forkOn)
import Control.Concurrent.MVar (newEmptyMVar, putMVar, takeMVar)
import Data.Bits (unsafeShiftL)
import Data.Int (Int64)

minDepth, maxDepth, rounds, threads :: Int
minDepth = 4
maxDepth = 16
rounds = 2
threads = 16

data Tree = Empty | Node !Tree !Tree

makeTree :: Int -> IO Tree
makeTree !d
  | d > 0 = do
      !l <- makeTree (d - 1)
      !r <- makeTree (d - 1)
      return $! Node l r
  | otherwise = return $! Node Empty Empty
{-# NOINLINE makeTree #-}

checkTree :: Tree -> Int64
checkTree Empty = 0
checkTree (Node Empty _) = 1
checkTree (Node l r) = 1 + checkTree l + checkTree r

worker :: IO Int64
worker = roundLoop 0 0
  where
    roundLoop !r !acc
      | r >= rounds = return acc
      | otherwise = do
          !s <- depthLoop minDepth acc
          roundLoop (r + 1) s
    depthLoop !depth !acc
      | depth > maxDepth = return acc
      | otherwise = do
          let !iters = ((1 :: Int) `unsafeShiftL` (maxDepth - depth + minDepth)) `quot` threads
              iterLoop !i !s
                | i >= iters = return s
                | otherwise = do
                    !t <- makeTree depth
                    iterLoop (i + 1) (s + checkTree t)
          !acc' <- iterLoop 0 acc
          depthLoop (depth + 2) acc'

main :: IO ()
main = do
  let !stretchDepth = maxDepth + 1
  !stretch <- makeTree stretchDepth
  let !stretchCheck = checkTree stretch

  !longLived <- makeTree maxDepth

  mvars <- mapM (\tid -> do
    mv <- newEmptyMVar
    _ <- forkOn tid (worker >>= \s -> putMVar mv $! s)
    return mv) [0 .. threads - 1]

  let collect [] !acc = return acc
      collect (mv : rest) !acc = do
        !s <- takeMVar mv
        collect rest (acc + s)
  !totalCheck <- collect mvars 0

  let !longCheck = checkTree longLived
  putStrLn ("RESULT=" ++ show stretchCheck ++ ":" ++ show totalCheck ++ ":" ++ show longCheck)
