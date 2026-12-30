{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftR, xor)
import Data.Word (Word64)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (mallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

insertionSort :: Ptr Word64 -> Int -> Int -> IO ()
insertionSort !a !lo !hi = outer (lo + 1)
  where
    outer !i
      | i > hi = return ()
      | otherwise = do
          !key <- peekElemOff a i
          let inner !j
                | j <= lo = pokeElemOff a j key
                | otherwise = do
                    !prev <- peekElemOff a (j - 1)
                    if prev > key
                      then do
                        pokeElemOff a j prev
                        inner (j - 1)
                      else pokeElemOff a j key
          inner i
          outer (i + 1)

quicksort :: Ptr Word64 -> Int -> IO ()
quicksort !a !n
  | n <= 1 = return ()
  | otherwise = do
      stackLo <- mallocArray 128 :: IO (Ptr Int)
      stackHi <- mallocArray 128 :: IO (Ptr Int)
      pokeElemOff stackLo 0 0
      pokeElemOff stackHi 0 (n - 1)

      let swap !p !q = do
            !vp <- peekElemOff a p
            !vq <- peekElemOff a q
            pokeElemOff a p vq
            pokeElemOff a q vp

          stackLoop !sp
            | sp <= 0 = return ()
            | otherwise = do
                let !sp' = sp - 1
                !lo0 <- peekElemOff stackLo sp'
                !hi0 <- peekElemOff stackHi sp'
                partLoop sp' lo0 hi0

          partLoop !sp !lo !hi
            | hi <= lo = stackLoop sp
            | hi - lo <= 16 = do
                insertionSort a lo hi
                stackLoop sp
            | otherwise = do
                let !mid = lo + ((hi - lo) `unsafeShiftR` 1)
                !vlo <- peekElemOff a lo
                !vmid <- peekElemOff a mid
                if vmid < vlo then swap lo mid else return ()
                !vlo2 <- peekElemOff a lo
                !vhi <- peekElemOff a hi
                if vhi < vlo2 then swap lo hi else return ()
                !vmid2 <- peekElemOff a mid
                !vhi2 <- peekElemOff a hi
                if vhi2 < vmid2 then swap mid hi else return ()
                !pivot <- peekElemOff a mid

                let scanI !i = do
                      !v <- peekElemOff a i
                      if v < pivot then scanI (i + 1) else return i
                    scanJ !j = do
                      !v <- peekElemOff a j
                      if v > pivot then scanJ (j - 1) else return j
                    hoare !i0 !j0 = do
                      !i <- scanI i0
                      !j <- scanJ j0
                      if i >= j
                        then return j
                        else do
                          swap i j
                          hoare (i + 1) (j - 1)

                !j <- hoare lo hi
                if j - lo < hi - (j + 1)
                  then
                    if j + 1 < hi
                      then do
                        pokeElemOff stackLo sp (j + 1)
                        pokeElemOff stackHi sp hi
                        partLoop (sp + 1) lo j
                      else partLoop sp lo j
                  else
                    if lo < j
                      then do
                        pokeElemOff stackLo sp lo
                        pokeElemOff stackHi sp j
                        partLoop (sp + 1) (j + 1) hi
                      else partLoop sp (j + 1) hi

      stackLoop 1
      free stackLo
      free stackHi

main :: IO ()
main = do
  let !n = 2000000 :: Int
  a <- mallocArray n :: IO (Ptr Word64)

  let fill !i !s
        | i >= n = return ()
        | otherwise = do
            let !s1 = s + 0x9E3779B97F4A7C15
                !z1 = (s1 `xor` (s1 `unsafeShiftR` 30)) * 0xBF58476D1CE4E5B9
                !z2 = (z1 `xor` (z1 `unsafeShiftR` 27)) * 0x94D049BB133111EB
                !z3 = z2 `xor` (z2 `unsafeShiftR` 31)
            pokeElemOff a i z3
            fill (i + 1) s1
  fill 0 0x123456789ABCDEF0

  quicksort a n

  let check !i
        | i >= n = return (1 :: Int)
        | otherwise = do
            !prev <- peekElemOff a (i - 1)
            !cur <- peekElemOff a i
            if prev > cur then return 0 else check (i + 1)
  !ok <- check 1
  !a0 <- peekElemOff a 0
  !amid <- peekElemOff a (n `unsafeShiftR` 1)
  !alast <- peekElemOff a (n - 1)
  free a
  putStrLn ("RESULT=" ++ show ok ++ ":" ++ show a0 ++ ":" ++ show amid ++ ":" ++ show alast)
