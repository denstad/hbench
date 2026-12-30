{-# LANGUAGE BangPatterns #-}

module Main (main) where

import Data.Bits (unsafeShiftR, (.&.), xor)
import Data.Char (ord)
import Data.Word (Word32, Word64, Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (callocArray, mallocArray, newArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

opChar, opRange, opAny, opSplit, opJmp, opMatch :: Word8
opChar = 0
opRange = 1
opAny = 2
opSplit = 3
opJmp = 4
opMatch = 5

numStates :: Int
numStates = 29

numLines :: Int
numLines = 400000

lineLen :: Int
lineLen = 64

data Prog = Prog
  { pOp :: !(Ptr Word8)
  , pC1 :: !(Ptr Word8)
  , pC2 :: !(Ptr Word8)
  , pX :: !(Ptr Int)
  , pY :: !(Ptr Int)
  }

newProg :: IO Prog
newProg = do
  let insts :: [(Word8, Word8, Word8, Int, Int)]
      insts =
        [ (opSplit, 0, 0, 3, 1)
        , (opAny, 0, 0, 0, 0)
        , (opJmp, 0, 0, 0, 0)
        , (opSplit, 0, 0, 4, 8)
        , (opChar, 101, 0, 0, 0)
        , (opChar, 114, 0, 0, 0)
        , (opChar, 114, 0, 0, 0)
        , (opJmp, 0, 0, 12, 0)
        , (opChar, 119, 0, 0, 0)
        , (opChar, 97, 0, 0, 0)
        , (opChar, 114, 0, 0, 0)
        , (opChar, 110, 0, 0, 0)
        , (opRange, 48, 57, 0, 0)
        , (opSplit, 0, 0, 12, 14)
        , (opChar, 58, 0, 0, 0)
        , (opRange, 97, 122, 0, 0)
        , (opSplit, 0, 0, 15, 17)
        , (opSplit, 0, 0, 18, 21)
        , (opChar, 100, 0, 0, 0)
        , (opChar, 120, 0, 0, 0)
        , (opJmp, 0, 0, 23, 0)
        , (opChar, 118, 0, 0, 0)
        , (opChar, 107, 0, 0, 0)
        , (opSplit, 0, 0, 24, 26)
        , (opRange, 48, 57, 0, 0)
        , (opJmp, 0, 0, 27, 0)
        , (opRange, 97, 102, 0, 0)
        , (opSplit, 0, 0, 23, 28)
        , (opMatch, 0, 0, 0, 0)
        ]
  ops <- newArray [o | (o, _, _, _, _) <- insts]
  c1s <- newArray [a | (_, a, _, _, _) <- insts]
  c2s <- newArray [b | (_, _, b, _, _) <- insts]
  xs <- newArray [x | (_, _, _, x, _) <- insts]
  ys <- newArray [y | (_, _, _, _, y) <- insts]
  return $! Prog ops c1s c2s xs ys

freeProg :: Prog -> IO ()
freeProg !p = do
  free (pOp p)
  free (pC1 p)
  free (pC2 p)
  free (pX p)
  free (pY p)

addState :: Prog -> Ptr Int -> Ptr Int -> Int -> Ptr Word32 -> Word32 -> Int -> IO Int
addState !prog !stk !lst !len0 !visited !gen !pc = do
  pokeElemOff stk 0 pc
  let loop !sp !len
        | sp <= 0 = return len
        | otherwise = do
            let !sp1 = sp - 1
            !s <- peekElemOff stk sp1
            !v <- peekElemOff visited s
            if v == gen
              then loop sp1 len
              else do
                pokeElemOff visited s gen
                !op <- peekElemOff (pOp prog) s
                if op == opSplit
                  then do
                    !sy <- peekElemOff (pY prog) s
                    !sx <- peekElemOff (pX prog) s
                    pokeElemOff stk sp1 sy
                    pokeElemOff stk sp sx
                    loop (sp + 1) len
                  else
                    if op == opJmp
                      then do
                        !sx <- peekElemOff (pX prog) s
                        pokeElemOff stk sp1 sx
                        loop sp len
                      else do
                        pokeElemOff lst len s
                        loop sp1 (len + 1)
  loop 1 len0
{-# INLINE addState #-}

nfaMatch :: Prog -> Ptr Int -> Ptr Int -> Ptr Int -> Ptr Word8 -> Int -> Ptr Word32 -> Word32 -> IO (Bool, Word32)
nfaMatch !prog !stk !cur !nxt !line !len !visited !gen0 = do
  let !gen1 = gen0 + 1
  !curLen0 <- addState prog stk cur 0 visited gen1 0
  let stepChar !i !cBuf !nBuf !curLen !gen
        | i >= len = do
            let checkFinal !k
                  | k >= curLen = return (False, gen)
                  | otherwise = do
                      !s <- peekElemOff cBuf k
                      !op <- peekElemOff (pOp prog) s
                      if op == opMatch then return (True, gen) else checkFinal (k + 1)
            checkFinal 0
        | otherwise = do
            !ch <- peekElemOff line i
            let !gen' = gen + 1
                stepStates !k !nxtLen
                  | k >= curLen = return (False, nxtLen)
                  | otherwise = do
                      !s <- peekElemOff cBuf k
                      !op <- peekElemOff (pOp prog) s
                      if op == opMatch
                        then return (True, nxtLen)
                        else
                          if op == opChar
                            then do
                              !c1 <- peekElemOff (pC1 prog) s
                              if ch == c1
                                then addState prog stk nBuf nxtLen visited gen' (s + 1) >>= stepStates (k + 1)
                                else stepStates (k + 1) nxtLen
                            else
                              if op == opRange
                                then do
                                  !c1 <- peekElemOff (pC1 prog) s
                                  !c2 <- peekElemOff (pC2 prog) s
                                  if ch >= c1 && ch <= c2
                                    then addState prog stk nBuf nxtLen visited gen' (s + 1) >>= stepStates (k + 1)
                                    else stepStates (k + 1) nxtLen
                                else
                                  if op == opAny
                                    then addState prog stk nBuf nxtLen visited gen' (s + 1) >>= stepStates (k + 1)
                                    else stepStates (k + 1) nxtLen
            (!matched, !nxtLen) <- stepStates 0 0
            if matched
              then return (True, gen')
              else
                if nxtLen == 0
                  then return (False, gen')
                  else stepChar (i + 1) nBuf cBuf nxtLen gen'
  stepChar 0 cur nxt curLen0 gen1

splitmix64 :: Word64 -> (Word64, Word64)
splitmix64 !st =
  let !s = st + 0x9E3779B97F4A7C15
      !z1 = (s `xor` (s `unsafeShiftR` 30)) * 0xBF58476D1CE4E5B9
      !z2 = (z1 `xor` (z1 `unsafeShiftR` 27)) * 0x94D049BB133111EB
      !z3 = z2 `xor` (z2 `unsafeShiftR` 31)
  in (s, z3)
{-# INLINE splitmix64 #-}

main :: IO ()
main = do
  prog <- newProg
  line <- mallocArray lineLen :: IO (Ptr Word8)
  visited <- callocArray numStates :: IO (Ptr Word32)
  cur <- mallocArray numStates :: IO (Ptr Int)
  nxt <- mallocArray numStates :: IO (Ptr Int)
  stk <- mallocArray 64 :: IO (Ptr Int)
  hexTbl <- newArray (map (fromIntegral . ord) "0123456789abcdef") :: IO (Ptr Word8)

  let runLoop !idx !rng !gen !matches !checksum
        | idx >= numLines = return (matches, checksum)
        | otherwise = do
            let (!rng1, !r0) = splitmix64 rng
                (!rng2, !r1) = splitmix64 rng1
                fillLine !i
                  | i >= lineLen = return ()
                  | otherwise = do
                      let !c = 97 + fromIntegral ((r0 + fromIntegral (i * 7 + idx)) `rem` 26) :: Word8
                      pokeElemOff line i c
                      fillLine (i + 1)
            fillLine 0
            let !pos0 = fromIntegral (r0 .&. 31) :: Int
                !kind = fromIntegral ((r0 `unsafeShiftR` 8) .&. 7) :: Int
            if kind < 5
              then do
                !pos1 <-
                  if (kind .&. 1) == 0
                    then do
                      pokeElemOff line pos0 101
                      pokeElemOff line (pos0 + 1) 114
                      pokeElemOff line (pos0 + 2) 114
                      return (pos0 + 3)
                    else do
                      pokeElemOff line pos0 119
                      pokeElemOff line (pos0 + 1) 97
                      pokeElemOff line (pos0 + 2) 114
                      pokeElemOff line (pos0 + 3) 110
                      return (pos0 + 4)
                pokeElemOff line pos1 (fromIntegral (48 + (r1 `rem` 10)))
                pokeElemOff line (pos1 + 1) (fromIntegral (48 + ((r1 `unsafeShiftR` 4) `rem` 10)))
                pokeElemOff line (pos1 + 2) (if kind == 4 then 95 else 58)
                pokeElemOff line (pos1 + 3) 115
                pokeElemOff line (pos1 + 4) 104
                pokeElemOff line (pos1 + 5) 100
                let !tag = r1 .&. 3
                if tag == 0
                  then do
                    pokeElemOff line (pos1 + 6) 100
                    pokeElemOff line (pos1 + 7) 120
                  else
                    if tag == 1
                      then do
                        pokeElemOff line (pos1 + 6) 118
                        pokeElemOff line (pos1 + 7) 107
                      else do
                        pokeElemOff line (pos1 + 6) 103
                        pokeElemOff line (pos1 + 7) 108
                !h0 <- peekElemOff hexTbl (fromIntegral ((r1 `unsafeShiftR` 8) .&. 15))
                !h1 <- peekElemOff hexTbl (fromIntegral ((r1 `unsafeShiftR` 12) .&. 15))
                pokeElemOff line (pos1 + 8) h0
                pokeElemOff line (pos1 + 9) h1
              else return ()

            (!ok, !gen') <- nfaMatch prog stk cur nxt line lineLen visited gen
            if ok
              then
                let !chk' = (checksum `xor` fromIntegral idx) * 1099511628211
                in runLoop (idx + 1) rng2 gen' (matches + 1) chk'
              else runLoop (idx + 1) rng2 gen' matches checksum

  (!matches, !checksum) <- runLoop 0 0xCAFEBABE12345678 0 (0 :: Word64) (14695981039346656037 :: Word64)
  free hexTbl
  free stk
  free nxt
  free cur
  free visited
  free line
  freeProg prog
  putStrLn ("RESULT=" ++ show matches ++ ":" ++ show checksum)
