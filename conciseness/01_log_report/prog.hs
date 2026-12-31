module Main (main) where

import Data.Char (isSpace, ord)
import Data.List (intercalate, sort, sortBy)
import qualified Data.Map.Strict as Map
import Data.Ord (Down (..), comparing)
import Numeric (showHex)

data Acc = Acc !Int !Int ![Int]

data Row = Row String Int Int Int Int Int Int Int

trim :: String -> String
trim = dropWhile isSpace . reverse . dropWhile isSpace . reverse

splitComma :: String -> [String]
splitComma s = case break (== ',') s of
  (a, ',' : rest) -> a : splitComma rest
  (a, _) -> [a]

parseUint :: String -> Maybe Int
parseUint [] = Nothing
parseUint cs
  | all (\c -> c >= '0' && c <= '9') cs = Just (foldl (\a c -> a * 10 + (fromEnum c - 48)) 0 cs)
  | otherwise = Nothing

processLines :: [String] -> (Int, Int, Int, Map.Map String Acc)
processLines = go False 0 0 0 Map.empty
  where
    go _ !m !f !bad !groups [] = (m, f, bad, groups)
    go !hdr !m !f !bad !groups (raw : rest) =
      let line = trim raw
      in if null line || head line == '#'
           then go hdr m f bad groups rest
           else if not hdr && line == "ts,env,service,path,status,latency_ms,bytes"
             then go True m f bad groups rest
             else case splitComma line of
               [tsS, env, svc, path, stS, latS, bytS] ->
                 case (parseUint tsS, parseUint stS, parseUint latS, parseUint bytS) of
                   (Just _, Just st, Just lat, Just byt)
                     | not (null env || null svc || null path) && st >= 100 && st <= 599 ->
                         if env /= "prod" || path == "/health"
                           then go hdr m (f + 1) bad groups rest
                           else
                             let err = if st >= 500 then 1 else 0
                                 upd Nothing = Just (Acc err byt [lat])
                                 upd (Just (Acc e b ls)) = Just (Acc (e + err) (b + byt) (lat : ls))
                             in go hdr (m + 1) f bad (Map.alter upd svc groups) rest
                   _ -> go hdr m f (bad + 1) groups rest
               _ -> go hdr m f (bad + 1) groups rest

summarize :: (String, Acc) -> Row
summarize (svc, Acc errs byt lats) =
  let sorted = sort lats
      cnt = length sorted
      idx = max 0 (min (cnt - 1) ((95 * cnt + 99) `div` 100 - 1))
  in Row svc cnt errs byt (head sorted) (sum sorted `div` cnt) (sorted !! idx) (last sorted)

escapeJsonChar :: Char -> String
escapeJsonChar '"' = "\\\""
escapeJsonChar '\\' = "\\\\"
escapeJsonChar '\b' = "\\b"
escapeJsonChar '\f' = "\\f"
escapeJsonChar '\n' = "\\n"
escapeJsonChar '\r' = "\\r"
escapeJsonChar '\t' = "\\t"
escapeJsonChar c
  | ord c < 0x20 =
      let h = showHex (ord c) ""
      in "\\u" ++ replicate (4 - length h) '0' ++ h
  | otherwise = [c]

escapeJson :: String -> String
escapeJson s = "\"" ++ concatMap escapeJsonChar s ++ "\""

formatRow :: Row -> String
formatRow (Row svc cnt errs byt mn avg p95 mx) =
  "{\"service\":" ++ escapeJson svc
    ++ ",\"count\":" ++ show cnt
    ++ ",\"errors\":" ++ show errs
    ++ ",\"bytes\":" ++ show byt
    ++ ",\"min_ms\":" ++ show mn
    ++ ",\"avg_ms\":" ++ show avg
    ++ ",\"p95_ms\":" ++ show p95
    ++ ",\"max_ms\":" ++ show mx ++ "}"

main :: IO ()
main = do
  input <- getContents
  let (matched, filtered, malformed, groups) = processLines (lines input)
      rows = sortBy (comparing (\(Row s _ e _ _ _ p _) -> (Down e, Down p, s))) (map summarize (Map.toList groups))
      body = intercalate "," (map formatRow rows)
  putStrLn $
    "RESULT={\"matched\":" ++ show matched
      ++ ",\"filtered\":" ++ show filtered
      ++ ",\"malformed\":" ++ show malformed
      ++ ",\"services\":[" ++ body ++ "]}"
