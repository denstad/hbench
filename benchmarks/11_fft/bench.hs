{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftL, unsafeShiftR, (.&.), xor)
import Data.Int (Int64)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (mallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

fftN :: Int
fftN = 262144

fftPasses :: Int
fftPasses = 12

piVal :: Double
piVal = 3.14159265358979323846

fftInplace :: Ptr Double -> Ptr Double -> Int -> IO ()
fftInplace !re !im !n = do
  let bitRev !i !j
        | i >= n = return ()
        | otherwise = do
            let stepBit !jv !bit
                  | (jv .&. bit) /= 0 = stepBit (jv `xor` bit) (bit `unsafeShiftR` 1)
                  | otherwise = jv `xor` bit
                !j' = stepBit j (n `unsafeShiftR` 1)
            if i < j'
              then do
                !ri <- peekElemOff re i
                !rj <- peekElemOff re j'
                pokeElemOff re i rj
                pokeElemOff re j' ri
                !ii <- peekElemOff im i
                !ij <- peekElemOff im j'
                pokeElemOff im i ij
                pokeElemOff im j' ii
              else return ()
            bitRev (i + 1) j'
  bitRev 1 0

  let stageLoop !len
        | len > n = return ()
        | otherwise = do
            let !half = len `unsafeShiftR` 1
                !ang = -2.0 * piVal / fromIntegral len
                !wlenR = cos ang
                !wlenI = sin ang
                blockLoop !i
                  | i >= n = return ()
                  | otherwise = do
                      let butter !k !wr !wi
                            | k >= half = return ()
                            | otherwise = do
                                let !u = i + k
                                    !v = u + half
                                !rv <- peekElemOff re v
                                !iv <- peekElemOff im v
                                !ur <- peekElemOff re u
                                !ui <- peekElemOff im u
                                let !vr = rv * wr - iv * wi
                                    !vi = rv * wi + iv * wr
                                pokeElemOff re u (ur + vr)
                                pokeElemOff im u (ui + vi)
                                pokeElemOff re v (ur - vr)
                                pokeElemOff im v (ui - vi)
                                butter (k + 1) (wr * wlenR - wi * wlenI) (wr * wlenI + wi * wlenR)
                      butter 0 1.0 0.0
                      blockLoop (i + len)
            blockLoop 0
            stageLoop (len `unsafeShiftL` 1)
  stageLoop 2

main :: IO ()
main = do
  re <- mallocArray fftN :: IO (Ptr Double)
  im <- mallocArray fftN :: IO (Ptr Double)

  let passLoop !p !sumR !sumI
        | p >= fftPasses = return (sumR, sumI)
        | otherwise = do
            let fill !i
                  | i >= fftN = return ()
                  | otherwise = do
                      let !v1 = (i * 73 + p * 31 + 19) .&. 1023
                          !v2 = (i * 19 + p * 97 + 7) .&. 1023
                      pokeElemOff re i ((fromIntegral v1 - 512.0) / 512.0)
                      pokeElemOff im i ((fromIntegral v2 - 512.0) / 1024.0)
                      fill (i + 1)
            fill 0
            fftInplace re im fftN
            let accum !i !sr !si
                  | i >= fftN = return (sr, si)
                  | otherwise = do
                      !rv <- peekElemOff re i
                      !iv <- peekElemOff im i
                      accum (i + 17) (sr + rv) (si + iv)
            (!sr', !si') <- accum 0 sumR sumI
            passLoop (p + 1) sr' si'

  (!sumR, !sumI) <- passLoop 0 0.0 0.0
  free re
  free im
  let !qr = truncate (sumR * 100.0 + (if sumR < 0.0 then -0.5 else 0.5)) :: Int64
      !qi = truncate (sumI * 100.0 + (if sumI < 0.0 then -0.5 else 0.5)) :: Int64
  putStrLn ("RESULT=" ++ show qr ++ ":" ++ show qi)
