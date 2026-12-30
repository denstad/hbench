{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits ((.&.))
import Data.Char (ord)
import Data.Int (Int64)
import Data.Word (Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (callocArray, mallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

appendStr :: Ptr Word8 -> Int -> String -> IO Int
appendStr !dst !pos [] = return pos
appendStr !dst !pos (c : cs) = do
  pokeElemOff dst pos (fromIntegral (ord c))
  appendStr dst (pos + 1) cs

appendI64 :: Ptr Word8 -> Ptr Word8 -> Int -> Int64 -> IO Int
appendI64 !dst !tmp !pos0 !v0 = do
  (!pos1, !v1) <-
    if v0 < 0
      then do
        pokeElemOff dst pos0 45
        return (pos0 + 1, -v0)
      else return (pos0, v0)
  !n <-
    if v1 == 0
      then pokeElemOff tmp 0 48 >> return 1
      else
        let digits !v !k
              | v <= 0 = return k
              | otherwise = do
                  pokeElemOff tmp k (fromIntegral (48 + (v `rem` 10)))
                  digits (v `quot` 10) (k + 1)
        in digits v1 0
  let flush !k !p
        | k <= 0 = return p
        | otherwise = do
            !b <- peekElemOff tmp (k - 1)
            pokeElemOff dst p b
            flush (k - 1) (p + 1)
  flush n pos1

-- Parser state slots in Ptr Int64:
-- 0: pos, 1: objCount, 2: strBytes, 3: intSum, 4: decSum, 5: trueCount
skipWs :: Ptr Word8 -> Int -> Ptr Int64 -> IO ()
skipWs !buf !len !st = do
  !pos0 <- fromIntegral <$> peekElemOff st 0
  let loop !p
        | p >= len = pokeElemOff st 0 (fromIntegral p)
        | otherwise = do
            !c <- peekElemOff buf p
            if c == 32 || c == 10 || c == 13 || c == 9
              then loop (p + 1)
              else pokeElemOff st 0 (fromIntegral p)
  loop pos0

parseString :: Ptr Word8 -> Int -> Ptr Int64 -> IO ()
parseString !buf !len !st = do
  !pos0 <- fromIntegral <$> peekElemOff st 0
  !sb0 <- peekElemOff st 2
  let loop !p !sb
        | p >= len = do
            pokeElemOff st 0 (fromIntegral p)
            pokeElemOff st 2 sb
        | otherwise = do
            !c <- peekElemOff buf p
            let !p1 = p + 1
            if c == 34
              then do
                pokeElemOff st 0 (fromIntegral p1)
                pokeElemOff st 2 sb
              else
                if c == 92 && p1 < len
                  then loop (p1 + 1) (sb + 1)
                  else loop p1 (sb + 1)
  loop (pos0 + 1) sb0

parseNumber :: Ptr Word8 -> Int -> Ptr Int64 -> IO ()
parseNumber !buf !len !st = do
  !pos0 <- fromIntegral <$> peekElemOff st 0
  (!sign, !pos1) <-
    if pos0 < len
      then do
        !c <- peekElemOff buf pos0
        if c == 45 then return (-1 :: Int64, pos0 + 1) else return (1, pos0)
      else return (1, pos0)
  let readInt !p !iv
        | p >= len = return (p, iv)
        | otherwise = do
            !c <- peekElemOff buf p
            if c >= 48 && c <= 57
              then readInt (p + 1) (iv * 10 + fromIntegral (c - 48))
              else return (p, iv)
  (!pos2, !iv) <- readInt pos1 0
  !isDot <-
    if pos2 < len
      then (== 46) <$> peekElemOff buf pos2
      else return False
  if isDot
    then do
      let readFrac !p !frac !digs
            | p >= len = return (p, frac, digs)
            | otherwise = do
                !c <- peekElemOff buf p
                if c >= 48 && c <= 57
                  then
                    if digs < (2 :: Int)
                      then readFrac (p + 1) (frac * 10 + fromIntegral (c - 48)) (digs + 1)
                      else readFrac (p + 1) frac digs
                  else return (p, frac, digs)
      (!pos3, !frac0, !digs0) <- readFrac (pos2 + 1) 0 0
      let padFrac !f !d
            | d < 2 = padFrac (f * 10) (d + 1)
            | otherwise = f
          !frac = padFrac frac0 digs0
      pokeElemOff st 0 (fromIntegral pos3)
      !ds <- peekElemOff st 4
      pokeElemOff st 4 (ds + sign * (iv * 100 + frac))
    else do
      pokeElemOff st 0 (fromIntegral pos2)
      !isum <- peekElemOff st 3
      pokeElemOff st 3 (isum + sign * iv)

parseObject :: Ptr Word8 -> Int -> Ptr Int64 -> IO ()
parseObject !buf !len !st = do
  !oc <- peekElemOff st 1
  pokeElemOff st 1 (oc + 1)
  !p0 <- peekElemOff st 0
  pokeElemOff st 0 (p0 + 1)
  skipWs buf len st
  !p1 <- fromIntegral <$> peekElemOff st 0
  if p1 < len
    then do
      !c1 <- peekElemOff buf p1
      if c1 == 125
        then pokeElemOff st 0 (fromIntegral (p1 + 1))
        else loop
    else return ()
  where
    loop = do
      !p <- fromIntegral <$> peekElemOff st 0
      if p >= len
        then return ()
        else do
          skipWs buf len st
          parseString buf len st
          skipWs buf len st
          !pc <- fromIntegral <$> peekElemOff st 0
          if pc < len
            then do
              !cc <- peekElemOff buf pc
              if cc == 58 then pokeElemOff st 0 (fromIntegral (pc + 1)) else return ()
            else return ()
          parseValue buf len st
          skipWs buf len st
          !pa <- fromIntegral <$> peekElemOff st 0
          if pa < len
            then do
              !ca <- peekElemOff buf pa
              if ca == 44
                then do
                  pokeElemOff st 0 (fromIntegral (pa + 1))
                  loop
                else
                  if ca == 125
                    then pokeElemOff st 0 (fromIntegral (pa + 1))
                    else return ()
            else return ()

parseArray :: Ptr Word8 -> Int -> Ptr Int64 -> IO ()
parseArray !buf !len !st = do
  !p0 <- peekElemOff st 0
  pokeElemOff st 0 (p0 + 1)
  skipWs buf len st
  !p1 <- fromIntegral <$> peekElemOff st 0
  if p1 < len
    then do
      !c1 <- peekElemOff buf p1
      if c1 == 93
        then pokeElemOff st 0 (fromIntegral (p1 + 1))
        else loop
    else return ()
  where
    loop = do
      !p <- fromIntegral <$> peekElemOff st 0
      if p >= len
        then return ()
        else do
          parseValue buf len st
          skipWs buf len st
          !pa <- fromIntegral <$> peekElemOff st 0
          if pa < len
            then do
              !ca <- peekElemOff buf pa
              if ca == 44
                then do
                  pokeElemOff st 0 (fromIntegral (pa + 1))
                  loop
                else
                  if ca == 93
                    then pokeElemOff st 0 (fromIntegral (pa + 1))
                    else return ()
            else return ()

parseValue :: Ptr Word8 -> Int -> Ptr Int64 -> IO ()
parseValue !buf !len !st = do
  skipWs buf len st
  !p <- fromIntegral <$> peekElemOff st 0
  if p >= len
    then return ()
    else do
      !c <- peekElemOff buf p
      case c of
        123 -> parseObject buf len st
        91 -> parseArray buf len st
        34 -> parseString buf len st
        116 -> do
          !tc <- peekElemOff st 5
          pokeElemOff st 5 (tc + 1)
          pokeElemOff st 0 (fromIntegral (p + 4))
        102 -> pokeElemOff st 0 (fromIntegral (p + 5))
        110 -> pokeElemOff st 0 (fromIntegral (p + 4))
        _ -> parseNumber buf len st

main :: IO ()
main = do
  let !count = 100000 :: Int64
      !cap = fromIntegral count * 128 + 64
  buf <- mallocArray cap :: IO (Ptr Word8)
  tmp <- mallocArray 32 :: IO (Ptr Word8)

  pokeElemOff buf 0 91
  let build !i !pos
        | i >= count = do
            pokeElemOff buf pos 93
            return (pos + 1)
        | otherwise = do
            !p1 <-
              if i > 0
                then pokeElemOff buf pos 44 >> return (pos + 1)
                else return pos
            !p2 <- appendStr buf p1 "{\"id\":"
            !p3 <- appendI64 buf tmp p2 i
            !p4 <-
              appendStr
                buf
                p3
                (if i `rem` 3 /= 0 then ",\"active\":true,\"score\":" else ",\"active\":false,\"score\":")
            !p5 <- appendI64 buf tmp p4 ((i * 17) `rem` 1000)
            pokeElemOff buf p5 46
            let !frac = (i * 31) `rem` 100
            !p6 <-
              if frac < 10
                then pokeElemOff buf (p5 + 1) 48 >> return (p5 + 2)
                else return (p5 + 1)
            !p7 <- appendI64 buf tmp p6 frac
            !p8 <-
              appendStr
                buf
                p7
                (if (i .&. 1) == 0 then ",\"tags\":[\"alpha\"," else ",\"tags\":[\"gamma\",")
            !p9 <-
              appendStr
                buf
                p8
                (if (i .&. 2) == 0 then "\"beta\"],\"meta\":{\"x\":" else "\"delta\"],\"meta\":{\"x\":")
            !p10 <- appendI64 buf tmp p9 ((i * 13) `rem` 500)
            !p11 <- appendStr buf p10 ",\"y\":"
            !p12 <- appendI64 buf tmp p11 (-((i * 7) `rem` 500))
            !p13 <- appendStr buf p12 "}}"
            build (i + 1) p13
  !totalLen <- build 0 1

  st <- callocArray 6 :: IO (Ptr Int64)
  parseValue buf totalLen st

  !objCount <- peekElemOff st 1
  !strBytes <- peekElemOff st 2
  !intSum <- peekElemOff st 3
  !decSum <- peekElemOff st 4
  !trueCount <- peekElemOff st 5

  free st
  free tmp
  free buf
  putStrLn
    ( "RESULT="
        ++ show objCount
        ++ ":"
        ++ show strBytes
        ++ ":"
        ++ show intSum
        ++ ":"
        ++ show decSum
        ++ ":"
        ++ show trueCount
    )
