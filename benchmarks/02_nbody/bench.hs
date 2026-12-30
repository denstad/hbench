{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Int (Int64)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (newArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

advance :: Ptr Double -> Ptr Double -> Ptr Double -> Ptr Double -> Ptr Double -> Ptr Double -> Ptr Double -> Int -> Double -> IO ()
advance !px !py !pz !vx !vy !vz !mass !n !dt = do
  let outer !i
        | i >= n = return ()
        | otherwise = do
            !ix <- peekElemOff px i
            !iy <- peekElemOff py i
            !iz <- peekElemOff pz i
            !ivx0 <- peekElemOff vx i
            !ivy0 <- peekElemOff vy i
            !ivz0 <- peekElemOff vz i
            !im <- peekElemOff mass i
            let inner !j !ivx !ivy !ivz
                  | j >= n = do
                      pokeElemOff vx i ivx
                      pokeElemOff vy i ivy
                      pokeElemOff vz i ivz
                  | otherwise = do
                      !jx <- peekElemOff px j
                      !jy <- peekElemOff py j
                      !jz <- peekElemOff pz j
                      !jvx <- peekElemOff vx j
                      !jvy <- peekElemOff vy j
                      !jvz <- peekElemOff vz j
                      !jm <- peekElemOff mass j
                      let !dx = ix - jx
                          !dy = iy - jy
                          !dz = iz - jz
                          !dist2 = dx * dx + dy * dy + dz * dz
                          !dist = sqrt dist2
                          !mag = dt / (dist2 * dist)
                          !mj = jm * mag
                          !mi = im * mag
                      pokeElemOff vx j (jvx + dx * mi)
                      pokeElemOff vy j (jvy + dy * mi)
                      pokeElemOff vz j (jvz + dz * mi)
                      inner (j + 1) (ivx - dx * mj) (ivy - dy * mj) (ivz - dz * mj)
            inner (i + 1) ivx0 ivy0 ivz0
            outer (i + 1)
  outer 0
  let posLoop !i
        | i >= n = return ()
        | otherwise = do
            !x <- peekElemOff px i
            !y <- peekElemOff py i
            !z <- peekElemOff pz i
            !xv <- peekElemOff vx i
            !yv <- peekElemOff vy i
            !zv <- peekElemOff vz i
            pokeElemOff px i (x + xv * dt)
            pokeElemOff py i (y + yv * dt)
            pokeElemOff pz i (z + zv * dt)
            posLoop (i + 1)
  posLoop 0

energy :: Ptr Double -> Ptr Double -> Ptr Double -> Ptr Double -> Ptr Double -> Ptr Double -> Ptr Double -> Int -> IO Double
energy !px !py !pz !vx !vy !vz !mass !n = outer 0 0.0
  where
    outer !i !e
      | i >= n = return e
      | otherwise = do
          !ix <- peekElemOff px i
          !iy <- peekElemOff py i
          !iz <- peekElemOff pz i
          !ivx <- peekElemOff vx i
          !ivy <- peekElemOff vy i
          !ivz <- peekElemOff vz i
          !im <- peekElemOff mass i
          let !e1 = e + 0.5 * im * (ivx * ivx + ivy * ivy + ivz * ivz)
              inner !j !acc
                | j >= n = outer (i + 1) acc
                | otherwise = do
                    !jx <- peekElemOff px j
                    !jy <- peekElemOff py j
                    !jz <- peekElemOff pz j
                    !jm <- peekElemOff mass j
                    let !dx = ix - jx
                        !dy = iy - jy
                        !dz = iz - jz
                        !d = sqrt (dx * dx + dy * dy + dz * dz)
                    inner (j + 1) (acc - (im * jm) / d)
          inner (i + 1) e1

main :: IO ()
main = do
  let !piVal = 3.141592653589793 :: Double
      !solar = 4.0 * piVal * piVal
      !days = 365.24 :: Double
  px <- newArray [0.0, 4.8414314424647209, 8.34336671824457987, 12.894369562139131, 15.3796971148509165]
  py <- newArray [0.0, -1.16032004402742839, 4.12479856412430479, -15.1111514016986312, -25.9193146099879641]
  pz <- newArray [0.0, -0.103622044471123109, -0.403523417114321381, -0.223307578892655734, 0.179258772950371181]
  vx <- newArray
    [ 0.0
    , 0.00166007664274403694 * days
    , -0.00276742510726862411 * days
    , 0.00296460137564761618 * days
    , 0.00268067772490389322 * days
    ]
  vy <- newArray
    [ 0.0
    , 0.00769901118419740425 * days
    , 0.00499852801234917238 * days
    , 0.0023784717395948095 * days
    , 0.00162824170038242295 * days
    ]
  vz <- newArray
    [ 0.0
    , -0.0000690460016972063023 * days
    , 0.0000230417297573763929 * days
    , -0.0000296589568540237556 * days
    , -0.000095159225451971587 * days
    ]
  mass <- newArray
    [ solar
    , 0.000954791938424326609 * solar
    , 0.000285885980666130812 * solar
    , 0.0000436624404335156298 * solar
    , 0.0000515138902046611451 * solar
    ]

  let initMom !i !mx !my !mz
        | i >= 5 = do
            pokeElemOff vx 0 (-mx / solar)
            pokeElemOff vy 0 (-my / solar)
            pokeElemOff vz 0 (-mz / solar)
        | otherwise = do
            !xv <- peekElemOff vx i
            !yv <- peekElemOff vy i
            !zv <- peekElemOff vz i
            !m <- peekElemOff mass i
            initMom (i + 1) (mx + xv * m) (my + yv * m) (mz + zv * m)
  initMom 0 0.0 0.0 0.0

  let stepLoop !s
        | s >= (20000000 :: Int) = return ()
        | otherwise = do
            advance px py pz vx vy vz mass 5 0.01
            stepLoop (s + 1)
  stepLoop 0

  !e <- energy px py pz vx vy vz mass 5
  free px
  free py
  free pz
  free vx
  free vy
  free vz
  free mass
  let !scaled = truncate (e * 1000000000.0 + (if e < 0.0 then -0.5 else 0.5)) :: Int64
  putStrLn ("RESULT=" ++ show scaled)
