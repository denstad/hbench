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

width, height, aa, threads :: Int
width = 1024
height = 1024
aa = 4
threads = 16

data Vec3 = Vec3 {-# UNPACK #-} !Double {-# UNPACK #-} !Double {-# UNPACK #-} !Double

data Hit
  = NoHit
  | Hit {-# UNPACK #-} !Double {-# UNPACK #-} !Vec3 {-# UNPACK #-} !Vec3 {-# UNPACK #-} !Double

vadd :: Vec3 -> Vec3 -> Vec3
vadd (Vec3 ax ay az) (Vec3 bx by bz) = Vec3 (ax + bx) (ay + by) (az + bz)
{-# INLINE vadd #-}

vsub :: Vec3 -> Vec3 -> Vec3
vsub (Vec3 ax ay az) (Vec3 bx by bz) = Vec3 (ax - bx) (ay - by) (az - bz)
{-# INLINE vsub #-}

vmul :: Vec3 -> Double -> Vec3
vmul (Vec3 ax ay az) !s = Vec3 (ax * s) (ay * s) (az * s)
{-# INLINE vmul #-}

vdot :: Vec3 -> Vec3 -> Double
vdot (Vec3 ax ay az) (Vec3 bx by bz) = ax * bx + ay * by + az * bz
{-# INLINE vdot #-}

vnorm :: Vec3 -> Vec3
vnorm !a = vmul a (1.0 / sqrt (vdot a a))
{-# INLINE vnorm #-}

checkSphere :: Vec3 -> Vec3 -> Vec3 -> Double -> Vec3 -> Double -> Double -> Hit -> (Double, Hit)
checkSphere !ro !rd !center !radius !color !refl !bestT !bestHit =
  let !oc = vsub ro center
      !b = vdot oc rd
      !c = vdot oc oc - radius * radius
      !disc = b * b - c
  in if disc > 0.0
       then
         let !s = sqrt disc
             !t0 = -b - s
             !t = if t0 < 1e-4 then -b + s else t0
         in if t > 1e-4 && t < bestT
              then
                let !p = vadd ro (vmul rd t)
                    !n = vmul (vsub p center) (1.0 / radius)
                in (t, Hit t n color refl)
              else (bestT, bestHit)
       else (bestT, bestHit)
{-# INLINE checkSphere #-}

intersectScene :: Vec3 -> Vec3 -> Hit
intersectScene !ro !rd@(Vec3 _ rdy _) =
  let (!t0, !h0) = checkSphere ro rd (Vec3 0.0 0.0 (-4.5)) 1.0 (Vec3 0.90 0.25 0.20) 0.35 1e30 NoHit
      (!t1, !h1) = checkSphere ro rd (Vec3 (-2.1) (-0.2) (-5.2)) 0.8 (Vec3 0.20 0.85 0.30) 0.25 t0 h0
      (!t2, !h2) = checkSphere ro rd (Vec3 2.0 0.1 (-5.0)) 0.9 (Vec3 0.20 0.45 0.95) 0.45 t1 h1
      (!t3, !h3) = checkSphere ro rd (Vec3 (-0.8) 1.2 (-6.2)) 0.7 (Vec3 0.95 0.85 0.20) 0.30 t2 h2
      (!t4, !h4) = checkSphere ro rd (Vec3 1.1 (-0.4) (-3.2)) 0.45 (Vec3 0.85 0.30 0.90) 0.50 t3 h3
      (!t5, !h5) = checkSphere ro rd (Vec3 (-1.2) (-0.55) (-3.4)) 0.35 (Vec3 0.25 0.90 0.90) 0.40 t4 h4
  in if rdy < -1e-6 || rdy > 1e-6
       then
         let !(Vec3 _ roy _) = ro
             !t = (-1.0 - roy) / rdy
         in if t > 1e-4 && t < t5
              then
                let !(Vec3 px _ pz) = vadd ro (vmul rd t)
                    !cx = floor (px * 1.5) :: Int
                    !cz = floor (pz * 1.5) :: Int
                    !chk = (cx + cz) .&. 1
                    !col = if chk /= 0 then Vec3 0.85 0.85 0.85 else Vec3 0.20 0.22 0.26
                in Hit t (Vec3 0.0 1.0 0.0) col 0.20
              else h5
       else h5
{-# INLINE intersectScene #-}

shadowSphere :: Vec3 -> Vec3 -> Double -> Vec3 -> Double -> Bool
shadowSphere !p !ldir !maxD !center !radius =
  let !oc = vsub p center
      !b = vdot oc ldir
      !c = vdot oc oc - radius * radius
      !disc = b * b - c
  in if disc > 0.0
       then
         let !t = -b - sqrt disc
         in t > 1e-4 && t < maxD
       else False
{-# INLINE shadowSphere #-}

inShadow :: Vec3 -> Vec3 -> Double -> Bool
inShadow !p !ldir !maxD =
  shadowSphere p ldir maxD (Vec3 0.0 0.0 (-4.5)) 1.0
    || shadowSphere p ldir maxD (Vec3 (-2.1) (-0.2) (-5.2)) 0.8
    || shadowSphere p ldir maxD (Vec3 2.0 0.1 (-5.0)) 0.9
    || shadowSphere p ldir maxD (Vec3 (-0.8) 1.2 (-6.2)) 0.7
    || shadowSphere p ldir maxD (Vec3 1.1 (-0.4) (-3.2)) 0.45
    || shadowSphere p ldir maxD (Vec3 (-1.2) (-0.55) (-3.4)) 0.35
{-# INLINE inShadow #-}

traceRay :: Vec3 -> Vec3 -> Vec3
traceRay !ro0 !rd0 = go (0 :: Int) ro0 rd0 (Vec3 0.0 0.0 0.0) 1.0
  where
    !lightPos = Vec3 4.0 6.0 (-1.0)
    go !bounce !ro !rd !accum !weight
      | bounce >= 4 = accum
      | otherwise =
          case intersectScene ro rd of
            NoHit ->
              let !(Vec3 _ rdy _) = rd
                  !sky = 0.5 * (rdy + 1.0)
                  !bg = Vec3 (0.15 + 0.35 * sky) (0.25 + 0.45 * sky) (0.45 + 0.50 * sky)
              in vadd accum (vmul bg weight)
            Hit t n (Vec3 colx coly colz) refl ->
              let !p = vadd ro (vmul rd t)
                  !toL = vsub lightPos p
                  !ldist = sqrt (vdot toL toL)
                  !ldir = vmul toL (1.0 / ldist)
                  !originBias = vadd p (vmul n 1e-4)
                  (!diff, !spec) =
                    if not (inShadow originBias ldir ldist)
                      then
                        let !ndl = vdot n ldir
                        in if ndl > 0.0
                             then
                               let !hvec = vnorm (vsub ldir rd)
                                   !ndh = vdot n hvec
                                   !sp =
                                     if ndh > 0.0
                                       then
                                         let !p2 = ndh * ndh
                                             !p4 = p2 * p2
                                             !p8 = p4 * p4
                                             !p16 = p8 * p8
                                         in p16 * p16 * 0.6
                                       else 0.0
                               in (ndl, sp)
                             else (0.0, 0.0)
                      else (0.0, 0.0)
                  !shade = 0.14 + 0.86 * diff
                  !localC = Vec3 (colx * shade + spec) (coly * shade + spec) (colz * shade + spec)
                  !accum' = vadd accum (vmul localC (weight * (1.0 - refl)))
                  !weight' = weight * refl
              in if weight' < 0.01
                   then accum'
                   else
                     let !rdn = vdot rd n
                         !rd' = vnorm (vsub rd (vmul n (2.0 * rdn)))
                     in go (bounce + 1) originBias rd' accum' weight'

clamp01 :: Double -> Double
clamp01 !v
  | v > 1.0 = 1.0
  | v < 0.0 = 0.0
  | otherwise = v
{-# INLINE clamp01 #-}

worker :: Int -> Ptr Double -> Ptr Double -> Ptr Double -> IO ()
worker !tid !rowR !rowG !rowB = rowLoop tid
  where
    !cam = Vec3 0.0 0.35 1.2
    !invAA = 1.0 / fromIntegral (aa * aa) :: Double
    !aaD = fromIntegral aa :: Double
    !wD = fromIntegral width :: Double
    !hD = fromIntegral height :: Double

    rowLoop !y
      | y >= height = return ()
      | otherwise = do
          let !yD = fromIntegral y :: Double
              loopX !x !rr !rg !rb
                | x >= width = do
                    pokeElemOff rowR y rr
                    pokeElemOff rowG y rg
                    pokeElemOff rowB y rb
                | otherwise =
                    let !xD = fromIntegral x :: Double
                        loopSy !sy !pr !pg !pb
                          | sy >= aa = loopX (x + 1) (rr + pr * invAA) (rg + pg * invAA) (rb + pb * invAA)
                          | otherwise =
                              let !v = 1.0 - 2.0 * (yD + (fromIntegral sy + 0.5) / aaD) / hD
                                  loopSx !sx !ar !ag !ab
                                    | sx >= aa = loopSy (sy + 1) ar ag ab
                                    | otherwise =
                                        let !u = 2.0 * (xD + (fromIntegral sx + 0.5) / aaD) / wD - 1.0
                                            !rd = vnorm (Vec3 u v (-1.6))
                                            !(Vec3 cx cy cz) = traceRay cam rd
                                        in loopSx (sx + 1) (ar + clamp01 cx) (ag + clamp01 cy) (ab + clamp01 cz)
                              in loopSx 0 pr pg pb
                    in loopSy 0 0.0 0.0 0.0
          loopX 0 0.0 0.0 0.0
          rowLoop (y + threads)

main :: IO ()
main = do
  rr <- mallocArray height :: IO (Ptr Double)
  rg <- mallocArray height :: IO (Ptr Double)
  rb <- mallocArray height :: IO (Ptr Double)

  mvars <- mapM (\tid -> do
    mv <- newEmptyMVar
    _ <- forkOn tid (worker tid rr rg rb >> putMVar mv ())
    return mv) [0 .. threads - 1]
  mapM_ takeMVar mvars

  let sumLoop !y !sr !sg !sb
        | y >= height = return (sr, sg, sb)
        | otherwise = do
            !vr <- peekElemOff rr y
            !vg <- peekElemOff rg y
            !vb <- peekElemOff rb y
            sumLoop (y + 1) (sr + vr) (sg + vg) (sb + vb)
  (!sumR, !sumG, !sumB) <- sumLoop 0 0.0 0.0 0.0

  free rr
  free rg
  free rb
  let !qr = truncate (sumR * 100.0 + 0.5) :: Int64
      !qg = truncate (sumG * 100.0 + 0.5) :: Int64
      !qb = truncate (sumB * 100.0 + 0.5) :: Int64
  putStrLn ("RESULT=" ++ show qr ++ ":" ++ show qg ++ ":" ++ show qb)
