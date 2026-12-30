{-# LANGUAGE BangPatterns #-}
{-# LANGUAGE UnboxedTuples #-}

module Main (main) where

import Control.Concurrent (forkOn)
import Control.Concurrent.MVar (newEmptyMVar, putMVar, takeMVar)
import Data.Bits (rotateR, unsafeShiftL, unsafeShiftR, (.&.), (.|.), xor)
import Data.Char (intToDigit)
import Data.Word (Word32, Word64, Word8)
import Foreign.Marshal.Alloc (free)
import Foreign.Marshal.Array (callocArray, mallocArray)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peekElemOff, pokeElemOff)

iv0, iv1, iv2, iv3, iv4, iv5, iv6, iv7 :: Word32
iv0 = 0x6A09E667
iv1 = 0xBB67AE85
iv2 = 0x3C6EF372
iv3 = 0xA54FF53A
iv4 = 0x510E527F
iv5 = 0x9B05688C
iv6 = 0x1F83D9AB
iv7 = 0x5BE0CD19

flagChunkStart, flagChunkEnd, flagParent, flagRoot :: Word32
flagChunkStart = 1
flagChunkEnd = 2
flagParent = 4
flagRoot = 8

threads, chunkBytes, numTasks :: Int
threads = 16
chunkBytes = 4 * 1024 * 1024
numTasks = 64

gFn :: Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> (# Word32, Word32, Word32, Word32 #)
gFn !a0 !b0 !c0 !d0 !mx !my =
  let !a1 = a0 + b0 + mx
      !d1 = rotateR (d0 `xor` a1) 16
      !c1 = c0 + d1
      !b1 = rotateR (b0 `xor` c1) 12
      !a2 = a1 + b1 + my
      !d2 = rotateR (d1 `xor` a2) 8
      !c2 = c1 + d2
      !b2 = rotateR (b1 `xor` c2) 7
  in (# a2, b2, c2, d2 #)
{-# INLINE gFn #-}

blake3Round
  :: Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32
  -> (# Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32, Word32 #)
blake3Round !s0 !s1 !s2 !s3 !s4 !s5 !s6 !s7 !s8 !s9 !s10 !s11 !s12 !s13 !s14 !s15 !m0 !m1 !m2 !m3 !m4 !m5 !m6 !m7 !m8 !m9 !m10 !m11 !m12 !m13 !m14 !m15 =
  let !(# a0, a4, a8, a12 #) = gFn s0 s4 s8 s12 m0 m1
      !(# a1, a5, a9, a13 #) = gFn s1 s5 s9 s13 m2 m3
      !(# a2, a6, a10, a14 #) = gFn s2 s6 s10 s14 m4 m5
      !(# a3, a7, a11, a15 #) = gFn s3 s7 s11 s15 m6 m7
      !(# b0, b5, b10, b15 #) = gFn a0 a5 a10 a15 m8 m9
      !(# b1, b6, b11, b12 #) = gFn a1 a6 a11 a12 m10 m11
      !(# b2, b7, b8, b13 #) = gFn a2 a7 a8 a13 m12 m13
      !(# b3, b4, b9, b14 #) = gFn a3 a4 a9 a14 m14 m15
  in (# b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11, b12, b13, b14, b15 #)
{-# INLINE blake3Round #-}

blake3Compress
  :: Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32
  -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32 -> Word32
  -> Word64 -> Word32 -> Word32 -> Ptr Word32 -> IO ()
blake3Compress !c0 !c1 !c2 !c3 !c4 !c5 !c6 !c7 !m0 !m1 !m2 !m3 !m4 !m5 !m6 !m7 !m8 !m9 !m10 !m11 !m12 !m13 !m14 !m15 !counter !blockLen !flags !outCv = do
  let !t0 = fromIntegral counter :: Word32
      !t1 = fromIntegral (counter `unsafeShiftR` 32) :: Word32
      !(# r0_0, r0_1, r0_2, r0_3, r0_4, r0_5, r0_6, r0_7, r0_8, r0_9, r0_10, r0_11, r0_12, r0_13, r0_14, r0_15 #) =
        blake3Round c0 c1 c2 c3 c4 c5 c6 c7 iv0 iv1 iv2 iv3 t0 t1 blockLen flags m0 m1 m2 m3 m4 m5 m6 m7 m8 m9 m10 m11 m12 m13 m14 m15
      !(# r1_0, r1_1, r1_2, r1_3, r1_4, r1_5, r1_6, r1_7, r1_8, r1_9, r1_10, r1_11, r1_12, r1_13, r1_14, r1_15 #) =
        blake3Round r0_0 r0_1 r0_2 r0_3 r0_4 r0_5 r0_6 r0_7 r0_8 r0_9 r0_10 r0_11 r0_12 r0_13 r0_14 r0_15 m2 m6 m3 m10 m7 m0 m4 m13 m1 m11 m12 m5 m9 m14 m15 m8
      !(# r2_0, r2_1, r2_2, r2_3, r2_4, r2_5, r2_6, r2_7, r2_8, r2_9, r2_10, r2_11, r2_12, r2_13, r2_14, r2_15 #) =
        blake3Round r1_0 r1_1 r1_2 r1_3 r1_4 r1_5 r1_6 r1_7 r1_8 r1_9 r1_10 r1_11 r1_12 r1_13 r1_14 r1_15 m3 m4 m10 m12 m13 m2 m7 m14 m6 m5 m9 m0 m11 m15 m8 m1
      !(# r3_0, r3_1, r3_2, r3_3, r3_4, r3_5, r3_6, r3_7, r3_8, r3_9, r3_10, r3_11, r3_12, r3_13, r3_14, r3_15 #) =
        blake3Round r2_0 r2_1 r2_2 r2_3 r2_4 r2_5 r2_6 r2_7 r2_8 r2_9 r2_10 r2_11 r2_12 r2_13 r2_14 r2_15 m10 m7 m12 m9 m14 m3 m13 m15 m4 m0 m11 m2 m5 m8 m1 m6
      !(# r4_0, r4_1, r4_2, r4_3, r4_4, r4_5, r4_6, r4_7, r4_8, r4_9, r4_10, r4_11, r4_12, r4_13, r4_14, r4_15 #) =
        blake3Round r3_0 r3_1 r3_2 r3_3 r3_4 r3_5 r3_6 r3_7 r3_8 r3_9 r3_10 r3_11 r3_12 r3_13 r3_14 r3_15 m12 m13 m9 m11 m15 m10 m14 m8 m7 m2 m5 m3 m0 m1 m6 m4
      !(# r5_0, r5_1, r5_2, r5_3, r5_4, r5_5, r5_6, r5_7, r5_8, r5_9, r5_10, r5_11, r5_12, r5_13, r5_14, r5_15 #) =
        blake3Round r4_0 r4_1 r4_2 r4_3 r4_4 r4_5 r4_6 r4_7 r4_8 r4_9 r4_10 r4_11 r4_12 r4_13 r4_14 r4_15 m9 m14 m11 m5 m8 m12 m15 m1 m13 m3 m0 m10 m2 m6 m4 m7
      !(# r6_0, r6_1, r6_2, r6_3, r6_4, r6_5, r6_6, r6_7, r6_8, r6_9, r6_10, r6_11, r6_12, r6_13, r6_14, r6_15 #) =
        blake3Round r5_0 r5_1 r5_2 r5_3 r5_4 r5_5 r5_6 r5_7 r5_8 r5_9 r5_10 r5_11 r5_12 r5_13 r5_14 r5_15 m11 m15 m5 m0 m1 m9 m8 m6 m14 m10 m2 m12 m3 m4 m7 m13
  pokeElemOff outCv 0 (r6_0 `xor` r6_8)
  pokeElemOff outCv 1 (r6_1 `xor` r6_9)
  pokeElemOff outCv 2 (r6_2 `xor` r6_10)
  pokeElemOff outCv 3 (r6_3 `xor` r6_11)
  pokeElemOff outCv 4 (r6_4 `xor` r6_12)
  pokeElemOff outCv 5 (r6_5 `xor` r6_13)
  pokeElemOff outCv 6 (r6_6 `xor` r6_14)
  pokeElemOff outCv 7 (r6_7 `xor` r6_15)

loadU32Le :: Ptr Word8 -> Int -> IO Word32
loadU32Le !p !off = do
  !b0 <- peekElemOff p off
  !b1 <- peekElemOff p (off + 1)
  !b2 <- peekElemOff p (off + 2)
  !b3 <- peekElemOff p (off + 3)
  return $!
    fromIntegral b0
      .|. (fromIntegral b1 `unsafeShiftL` 8)
      .|. (fromIntegral b2 `unsafeShiftL` 16)
      .|. (fromIntegral b3 `unsafeShiftL` 24)
{-# INLINE loadU32Le #-}

hashChunk1024 :: Ptr Word8 -> Int -> Word64 -> Ptr Word32 -> IO ()
hashChunk1024 !buf !chunkOff !counter !outCv = do
  pokeElemOff outCv 0 iv0
  pokeElemOff outCv 1 iv1
  pokeElemOff outCv 2 iv2
  pokeElemOff outCv 3 iv3
  pokeElemOff outCv 4 iv4
  pokeElemOff outCv 5 iv5
  pokeElemOff outCv 6 iv6
  pokeElemOff outCv 7 iv7
  let go !b
        | b >= (16 :: Int) = return ()
        | otherwise = do
            !c0 <- peekElemOff outCv 0
            !c1 <- peekElemOff outCv 1
            !c2 <- peekElemOff outCv 2
            !c3 <- peekElemOff outCv 3
            !c4 <- peekElemOff outCv 4
            !c5 <- peekElemOff outCv 5
            !c6 <- peekElemOff outCv 6
            !c7 <- peekElemOff outCv 7
            let !bp = chunkOff + (b `unsafeShiftL` 6)
            !w0 <- loadU32Le buf bp
            !w1 <- loadU32Le buf (bp + 4)
            !w2 <- loadU32Le buf (bp + 8)
            !w3 <- loadU32Le buf (bp + 12)
            !w4 <- loadU32Le buf (bp + 16)
            !w5 <- loadU32Le buf (bp + 20)
            !w6 <- loadU32Le buf (bp + 24)
            !w7 <- loadU32Le buf (bp + 28)
            !w8 <- loadU32Le buf (bp + 32)
            !w9 <- loadU32Le buf (bp + 36)
            !w10 <- loadU32Le buf (bp + 40)
            !w11 <- loadU32Le buf (bp + 44)
            !w12 <- loadU32Le buf (bp + 48)
            !w13 <- loadU32Le buf (bp + 52)
            !w14 <- loadU32Le buf (bp + 56)
            !w15 <- loadU32Le buf (bp + 60)
            let !fl = (if b == 0 then flagChunkStart else 0) .|. (if b == 15 then flagChunkEnd else 0)
            blake3Compress c0 c1 c2 c3 c4 c5 c6 c7 w0 w1 w2 w3 w4 w5 w6 w7 w8 w9 w10 w11 w12 w13 w14 w15 counter 64 fl outCv
            go (b + 1)
  go 0

worker :: Int -> Ptr Word8 -> Ptr Word8 -> IO ()
worker !tid !buf !digests = do
  cvStack <- mallocArray (32 * 8) :: IO (Ptr Word32)
  newCv <- mallocArray 8 :: IO (Ptr Word32)

  let mergeLoop !stackLen !totalChunks
        | (totalChunks .&. 1) /= 0 = return stackLen
        | otherwise = do
            let !sl' = stackLen - 1
                !base = sl' `unsafeShiftL` 3
            !l0 <- peekElemOff cvStack base
            !l1 <- peekElemOff cvStack (base + 1)
            !l2 <- peekElemOff cvStack (base + 2)
            !l3 <- peekElemOff cvStack (base + 3)
            !l4 <- peekElemOff cvStack (base + 4)
            !l5 <- peekElemOff cvStack (base + 5)
            !l6 <- peekElemOff cvStack (base + 6)
            !l7 <- peekElemOff cvStack (base + 7)
            !r0 <- peekElemOff newCv 0
            !r1 <- peekElemOff newCv 1
            !r2 <- peekElemOff newCv 2
            !r3 <- peekElemOff newCv 3
            !r4 <- peekElemOff newCv 4
            !r5 <- peekElemOff newCv 5
            !r6 <- peekElemOff newCv 6
            !r7 <- peekElemOff newCv 7
            let !fl = flagParent .|. (if totalChunks == 4096 && sl' == 0 then flagRoot else 0)
            blake3Compress iv0 iv1 iv2 iv3 iv4 iv5 iv6 iv7 l0 l1 l2 l3 l4 l5 l6 l7 r0 r1 r2 r3 r4 r5 r6 r7 0 64 fl newCv
            mergeLoop sl' (totalChunks `unsafeShiftR` 1)

      taskLoop !taskId
        | taskId >= numTasks = return ()
        | otherwise = do
            let !baseCounter = fromIntegral taskId * 4096 :: Word64
                chunkLoop !off !stackLen !localChunks
                  | off >= chunkBytes = return ()
                  | otherwise = do
                      hashChunk1024 buf off (baseCounter + localChunks) newCv
                      let !lc' = localChunks + 1
                      !sl' <- mergeLoop stackLen lc'
                      let !base = sl' `unsafeShiftL` 3
                          storeCv !i
                            | i >= 8 = return ()
                            | otherwise = peekElemOff newCv i >>= pokeElemOff cvStack (base + i) >> storeCv (i + 1)
                      storeCv 0
                      chunkLoop (off + 1024) (sl' + 1) lc'
            chunkLoop 0 0 0
            let !dstOff = taskId * 32
                writeDigest !i
                  | i >= 8 = return ()
                  | otherwise = do
                      !word <- peekElemOff cvStack i
                      let !o = dstOff + i * 4
                      pokeElemOff digests o (fromIntegral (word .&. 0xFF))
                      pokeElemOff digests (o + 1) (fromIntegral ((word `unsafeShiftR` 8) .&. 0xFF))
                      pokeElemOff digests (o + 2) (fromIntegral ((word `unsafeShiftR` 16) .&. 0xFF))
                      pokeElemOff digests (o + 3) (fromIntegral ((word `unsafeShiftR` 24) .&. 0xFF))
                      writeDigest (i + 1)
            writeDigest 0
            taskLoop (taskId + threads)

  taskLoop tid
  free newCv
  free cvStack

hexByte :: Word8 -> String
hexByte !b = [intToDigit (fromIntegral (b `unsafeShiftR` 4)), intToDigit (fromIntegral (b .&. 0x0F))]

main :: IO ()
main = do
  buf <- mallocArray chunkBytes :: IO (Ptr Word8)
  let fillBuf !i
        | i >= chunkBytes = return ()
        | otherwise = do
            pokeElemOff buf i (fromIntegral (((i * 31 + 17) `xor` (i `unsafeShiftR` 7)) .&. 0xFF))
            fillBuf (i + 1)
  fillBuf 0

  digests <- mallocArray (numTasks * 32) :: IO (Ptr Word8)
  mvars <- mapM (\tid -> do
    mv <- newEmptyMVar
    _ <- forkOn tid (worker tid buf digests >> putMVar mv ())
    return mv) [0 .. threads - 1]
  mapM_ takeMVar mvars

  xorD <- callocArray 32 :: IO (Ptr Word8)
  let foldTasks !t !fnv
        | t >= numTasks = return fnv
        | otherwise = do
            let !base = t * 32
                foldBytes !k !f
                  | k >= 32 = return f
                  | otherwise = do
                      !b <- peekElemOff digests (base + k)
                      !prev <- peekElemOff xorD k
                      pokeElemOff xorD k (prev `xor` b)
                      foldBytes (k + 1) ((f `xor` fromIntegral b) * 1099511628211)
            !fnv' <- foldBytes 0 fnv
            foldTasks (t + 1) fnv'
  !fnvVal <- foldTasks 0 (14695981039346656037 :: Word64)

  let collectHex !k
        | k >= 32 = return ""
        | otherwise = do
            !b <- peekElemOff xorD k
            rest <- collectHex (k + 1)
            return (hexByte b ++ rest)
  hexStr <- collectHex 0

  free xorD
  free digests
  free buf
  putStrLn ("RESULT=" ++ hexStr ++ ":" ++ show fnvVal)
