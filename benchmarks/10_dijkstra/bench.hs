{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftL, unsafeShiftR, xor)
import Data.Word (Word32, Word64)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (mallocArray, reallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

numNodes :: Int
numNodes = 200000

deg :: Int
deg = 6

numEdges :: Int
numEdges = numNodes * deg

infDist :: Word64
infDist = 0x3fffffffffffffff

splitmix64 :: Word64 -> (Word64, Word64)
splitmix64 !st =
  let !s = st + 0x9e3779b97f4a7c15
      !z1 = (s `xor` (s `unsafeShiftR` 30)) * 0xbf58476d1ce4e5b9
      !z2 = (z1 `xor` (z1 `unsafeShiftR` 27)) * 0x94d049bb133111eb
      !z3 = z2 `xor` (z2 `unsafeShiftR` 31)
  in (s, z3)
{-# INLINE splitmix64 #-}

data Heap = Heap
  { hDist :: !(Ptr Word64)
  , hNode :: !(Ptr Word32)
  , hLen :: !Int
  , hCap :: !Int
  }

heapPush :: Heap -> Word64 -> Word32 -> IO Heap
heapPush !h0 !d !nd = do
  !h <-
    if hLen h0 == hCap h0
      then do
        let !ncap = if hCap h0 == 0 then 1024 else hCap h0 * 2
        hd' <- reallocArray (hDist h0) ncap
        hn' <- reallocArray (hNode h0) ncap
        return $! Heap hd' hn' (hLen h0) ncap
      else return h0
  let !hd = hDist h
      !hn = hNode h
      !i0 = hLen h
      siftUp !i
        | i <= 0 = do
            pokeElemOff hd 0 d
            pokeElemOff hn 0 nd
        | otherwise = do
            let !p = (i - 1) `unsafeShiftR` 1
            !pd <- peekElemOff hd p
            if pd <= d
              then do
                pokeElemOff hd i d
                pokeElemOff hn i nd
              else do
                !pn <- peekElemOff hn p
                pokeElemOff hd i pd
                pokeElemOff hn i pn
                siftUp p
  siftUp i0
  return $! h { hLen = i0 + 1 }

heapPop :: Heap -> IO (Word64, Word32, Heap)
heapPop !h = do
  let !hd = hDist h
      !hn = hNode h
  !topD <- peekElemOff hd 0
  !topN <- peekElemOff hn 0
  let !n = hLen h - 1
  if n > 0
    then do
      !lastD <- peekElemOff hd n
      !lastN <- peekElemOff hn n
      let siftDown !i = do
            let !l = (i `unsafeShiftL` 1) + 1
            if l >= n
              then do
                pokeElemOff hd i lastD
                pokeElemOff hn i lastN
              else do
                let !r = l + 1
                !ld <- peekElemOff hd l
                (!c, !cd) <-
                  if r < n
                    then do
                      !rd <- peekElemOff hd r
                      if rd < ld then return (r, rd) else return (l, ld)
                    else return (l, ld)
                if lastD <= cd
                  then do
                    pokeElemOff hd i lastD
                    pokeElemOff hn i lastN
                  else do
                    !cn <- peekElemOff hn c
                    pokeElemOff hd i cd
                    pokeElemOff hn i cn
                    siftDown c
      siftDown 0
    else return ()
  return (topD, topN, h { hLen = n })

main :: IO ()
main = do
  toArr <- mallocArray numEdges :: IO (Ptr Word32)
  wtArr <- mallocArray numEdges :: IO (Ptr Word32)
  distArr <- mallocArray numNodes :: IO (Ptr Word64)

  let buildGraph !u !rng
        | u >= numNodes = return ()
        | otherwise = do
            let !base = u * deg
                !nxt = if u + 1 < numNodes then fromIntegral (u + 1) else 0
                (!rng1, !r0) = splitmix64 rng
            pokeElemOff toArr base nxt
            pokeElemOff wtArr base (fromIntegral ((r0 `rem` 997) + 1))
            let fillDeg !k !rg
                  | k >= deg = return rg
                  | otherwise = do
                      let (!rg1, !r1) = splitmix64 rg
                          (!rg2, !r2) = splitmix64 rg1
                      pokeElemOff toArr (base + k) (fromIntegral (r1 `rem` fromIntegral numNodes))
                      pokeElemOff wtArr (base + k) (fromIntegral ((r2 `rem` 997) + 1))
                      fillDeg (k + 1) rg2
            !rng2 <- fillDeg 1 rng1
            buildGraph (u + 1) rng2
  buildGraph 0 0x123456789abcdef0

  hdInit <- mallocArray 1024 :: IO (Ptr Word64)
  hnInit <- mallocArray 1024 :: IO (Ptr Word32)
  let !hInit = Heap hdInit hnInit 0 1024

      runSrc !src !h0 !chk !mx
        | src >= (3 :: Int) = return (h0, chk, mx)
        | otherwise = do
            let initDist !i
                  | i >= numNodes = return ()
                  | otherwise = pokeElemOff distArr i infDist >> initDist (i + 1)
            initDist 0
            pokeElemOff distArr src 0
            h1 <- heapPush (h0 { hLen = 0 }) 0 (fromIntegral src)

            let dijkstra !h
                  | hLen h <= 0 = return h
                  | otherwise = do
                      (!cd, !cn, !h') <- heapPop h
                      let !u = fromIntegral cn :: Int
                      !du <- peekElemOff distArr u
                      if cd > du
                        then dijkstra h'
                        else do
                          let !base = u * deg
                              relax !k !hq
                                | k >= deg = return hq
                                | otherwise = do
                                    !v32 <- peekElemOff toArr (base + k)
                                    !w32 <- peekElemOff wtArr (base + k)
                                    let !v = fromIntegral v32 :: Int
                                        !nd = cd + fromIntegral w32
                                    !dv <- peekElemOff distArr v
                                    if nd < dv
                                      then do
                                        pokeElemOff distArr v nd
                                        hq' <- heapPush hq nd v32
                                        relax (k + 1) hq'
                                      else relax (k + 1) hq
                          h'' <- relax 0 h'
                          dijkstra h''
            hEnd <- dijkstra h1

            let sumLoop !i !cAcc !mAcc
                  | i >= numNodes = return (cAcc, mAcc)
                  | otherwise = do
                      !d <- peekElemOff distArr i
                      let !m' = if d > mAcc then d else mAcc
                      sumLoop (i + 1) (cAcc + d) m'
            (!chk', !mx') <- sumLoop 0 chk mx
            runSrc (src + 1) hEnd chk' mx'

  (hFinal, !checksum, !maxDist) <- runSrc 0 hInit 0 0
  free (hDist hFinal)
  free (hNode hFinal)
  free distArr
  free wtArr
  free toArr
  putStrLn ("RESULT=" ++ show checksum ++ " " ++ show maxDist)
