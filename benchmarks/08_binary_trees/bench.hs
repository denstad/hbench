{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftL)
import Data.Int (Int64)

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

main :: IO ()
main = do
  let !minDepth = 4 :: Int
      !maxDepth = 16 :: Int
      !stretchDepth = maxDepth + 1
  !stretch <- makeTree stretchDepth
  let !stretchCheck = checkTree stretch

  !longLived <- makeTree maxDepth

  let depthLoop !depth !total
        | depth > maxDepth = return total
        | otherwise = do
            let !iterations = (1 :: Int) `unsafeShiftL` (maxDepth - depth + minDepth)
                iterLoop !i !acc
                  | i >= iterations = return acc
                  | otherwise = do
                      !t <- makeTree depth
                      iterLoop (i + 1) (acc + checkTree t)
            !chk <- iterLoop 0 0
            depthLoop (depth + 2) (total + chk)
  !totalCheck <- depthLoop minDepth 0

  let !longCheck = checkTree longLived
  putStrLn ("RESULT=" ++ show stretchCheck ++ ":" ++ show totalCheck ++ ":" ++ show longCheck)
