module Types.Decoders exposing (..)

import Json.Decode as Decode exposing (Decoder)
import Json.Decode.Pipeline as Pipeline
import Time
import Types exposing (..)



-- Basic Decoders


scanStatusDecoder : Decoder ScanStatus
scanStatusDecoder =
    Decode.string
        |> Decode.andThen
            (\str ->
                case str of
                    "pending" ->
                        Decode.succeed Pending

                    "running" ->
                        Decode.succeed Running

                    "completed" ->
                        Decode.succeed Completed

                    "failed" ->
                        Decode.succeed Failed

                    "stopped" ->
                        Decode.succeed Stopped

                    _ ->
                        Decode.fail ("Invalid scan status: " ++ str)
            )


extractorTypeDecoder : Decoder ExtractorType
extractorTypeDecoder =
    Decode.string
        |> Decode.andThen
            (\str ->
                case str of
                    "yaml" ->
                        Decode.succeed Yaml

                    "json" ->
                        Decode.succeed Json

                    "env" ->
                        Decode.succeed Env

                    "ini" ->
                        Decode.succeed Ini

                    "xml" ->
                        Decode.succeed Xml

                    _ ->
                        Decode.fail ("Invalid extractor type: " ++ str)
            )


targetTypeDecoder : Decoder TargetType
targetTypeDecoder =
    Decode.string
        |> Decode.andThen
            (\str ->
                case str of
                    "local" ->
                        Decode.succeed Local

                    "git" ->
                        Decode.succeed Git

                    "docker" ->
                        Decode.succeed Docker

                    "ssh" ->
                        Decode.succeed SSH

                    "s3" ->
                        Decode.succeed S3

                    _ ->
                        Decode.fail ("Invalid target type: " ++ str)
            )


flexibleTargetTypeDecoder : Decoder TargetType
flexibleTargetTypeDecoder =
    Decode.oneOf
        [ Decode.null Local -- Handle null values, default to Local
        , targetTypeDecoder -- Handle string values normally
        ]


timestampDecoder : Decoder Time.Posix
timestampDecoder =
    Decode.int |> Decode.map Time.millisToPosix



-- Custom decoder for follow_symlinks that handles both boolean and number formats


followSymlinksDecoder : Decoder (Maybe Bool)
followSymlinksDecoder =
    Decode.oneOf
        [ Decode.null Nothing
        , Decode.bool |> Decode.map Just
        , Decode.int
            |> Decode.andThen
                (\value ->
                    case value of
                        0 ->
                            Decode.succeed (Just False)

                        1 ->
                            Decode.succeed (Just True)

                        _ ->
                            Decode.fail ("Invalid number for follow_symlinks: " ++ String.fromInt value)
                )
        ]


flexibleIntDecoder : Decoder (Maybe Int)
flexibleIntDecoder =
    Decode.oneOf
        [ Decode.null Nothing
        , Decode.int |> Decode.map Just
        , Decode.string
            |> Decode.andThen
                (\str ->
                    case String.toInt str of
                        Just int ->
                            Decode.succeed (Just int)

                        Nothing ->
                            Decode.fail ("Expected an integer or integer string, got: " ++ str)
                )
        ]


flexibleFlagsDecoder : Decoder (Maybe (List String))
flexibleFlagsDecoder =
    Decode.oneOf
        [ Decode.null Nothing
        , Decode.list Decode.string |> Decode.map Just
        , Decode.string
            |> Decode.andThen
                (\str ->
                    -- Convert string like "gi" to list like ["g", "i"]
                    let
                        flagsList =
                            String.split "" str
                    in
                    Decode.succeed (Just flagsList)
                )
        ]



-- Pattern Decoder


patternDecoder : Decoder Pattern
patternDecoder =
    Decode.succeed Pattern
        |> Pipeline.required "name" Decode.string
        |> Pipeline.required "regex" Decode.string
        |> Pipeline.optional "flags" flexibleFlagsDecoder Nothing
        |> Pipeline.optional "description" (Decode.nullable Decode.string) Nothing



-- Extractor Decoder


extractorDecoder : Decoder Extractor
extractorDecoder =
    Decode.succeed Extractor
        |> Pipeline.required "type" extractorTypeDecoder
        |> Pipeline.required "path" Decode.string
        |> Pipeline.optional "key" (Decode.nullable Decode.string) Nothing



-- File Filter Decoder


fileFilterDecoder : Decoder FileFilter
fileFilterDecoder =
    Decode.succeed FileFilter
        |> Pipeline.optional "extensions" (Decode.nullable (Decode.list Decode.string)) Nothing
        |> Pipeline.optional "exclude_patterns" (Decode.nullable (Decode.list Decode.string)) Nothing
        |> Pipeline.optional "include_patterns" (Decode.nullable (Decode.list Decode.string)) Nothing
        |> Pipeline.optional "max_size" (Decode.nullable Decode.int) Nothing



-- Scan Profile Decoder


scanProfileDecoder : Decoder ScanProfile
scanProfileDecoder =
    Decode.succeed ScanProfile
        |> Pipeline.required "id" Decode.string
        |> Pipeline.required "name" Decode.string
        |> Pipeline.optional "description" (Decode.nullable Decode.string) Nothing
        |> Pipeline.required "patterns" (Decode.list patternDecoder)
        |> Pipeline.optional "extractors" (Decode.nullable (Decode.list extractorDecoder)) Nothing
        |> Pipeline.required "file_filter" fileFilterDecoder
        |> Pipeline.required "created_at" timestampDecoder
        |> Pipeline.required "updated_at" timestampDecoder



-- Scan Target Decoder


scanTargetDecoder : Decoder ScanTarget
scanTargetDecoder =
    Decode.succeed ScanTarget
        |> Pipeline.optional "type" flexibleTargetTypeDecoder Local
        |> Pipeline.required "path" Decode.string
        |> Pipeline.optional "credentials" (Decode.nullable Decode.value) Nothing
        |> Pipeline.optional "options" (Decode.nullable Decode.value) Nothing



-- Scan Config Decoder


scanConfigDecoder : Decoder ScanConfig
scanConfigDecoder =
    Decode.succeed ScanConfig
        |> Pipeline.required "id" Decode.string
        |> Pipeline.required "profile_id" Decode.string
        |> Pipeline.required "target" scanTargetDecoder
        |> Pipeline.optional "parallel_jobs" flexibleIntDecoder Nothing
        |> Pipeline.optional "max_depth" flexibleIntDecoder Nothing
        |> Pipeline.optional "follow_symlinks" followSymlinksDecoder Nothing
        |> Pipeline.required "created_at" timestampDecoder



-- Match Decoder


matchDecoder : Decoder Match
matchDecoder =
    Decode.succeed Match
        |> Pipeline.required "file" Decode.string
        |> Pipeline.required "line" Decode.int
        |> Pipeline.required "column" Decode.int
        |> Pipeline.required "pattern_name" Decode.string
        |> Pipeline.required "content" Decode.string
        |> Pipeline.optional "context" (Decode.nullable (Decode.list Decode.string)) Nothing



-- Scan Stats Decoder


scanStatsDecoder : Decoder ScanStats
scanStatsDecoder =
    Decode.succeed ScanStats
        |> Pipeline.required "files_scanned" Decode.int
        |> Pipeline.required "matches_found" Decode.int
        |> Pipeline.required "duration_ms" Decode.int
        |> Pipeline.optional "errors" (Decode.nullable (Decode.list Decode.string)) Nothing



-- Scan Result Decoder


scanResultDecoder : Decoder ScanResult
scanResultDecoder =
    Decode.succeed ScanResult
        |> Pipeline.required "scan_id" Decode.string
        |> Pipeline.required "matches" (Decode.list matchDecoder)
        |> Pipeline.required "stats" scanStatsDecoder
        |> Pipeline.required "completed_at" timestampDecoder



-- Full Scan Decoder


scanDecoder : Decoder Scan
scanDecoder =
    Decode.succeed
        (\config status result error ->
            { config = config
            , status = status
            , result = result
            , error = error
            }
        )
        |> Pipeline.custom
            (Decode.succeed ScanConfig
                |> Pipeline.required "id" Decode.string
                |> Pipeline.required "profile_id" Decode.string
                |> Pipeline.required "target" scanTargetDecoder
                |> Pipeline.optional "parallel_jobs" flexibleIntDecoder Nothing
                |> Pipeline.optional "max_depth" flexibleIntDecoder Nothing
                |> Pipeline.optional "follow_symlinks" followSymlinksDecoder Nothing
                |> Pipeline.required "created_at" timestampDecoder
            )
        |> Pipeline.required "status" scanStatusDecoder
        |> Pipeline.optional "result" (Decode.nullable scanResultDecoder) Nothing
        |> Pipeline.optional "error" (Decode.nullable Decode.string) Nothing



-- WebSocket Message Decoder


webSocketMsgDecoder : Decoder WebSocketMsg
webSocketMsgDecoder =
    Decode.field "type" Decode.string
        |> Decode.andThen
            (\msgType ->
                case msgType of
                    "welcome" ->
                        Decode.map Welcome (Decode.field "message" Decode.string)

                    "scan.started" ->
                        Decode.map ScanStarted (Decode.field "scan_id" Decode.string)

                    "scan.completed" ->
                        Decode.map ScanCompleted (Decode.field "scan_id" Decode.string)

                    "scan.failed" ->
                        Decode.map2 ScanFailed
                            (Decode.field "scan_id" Decode.string)
                            (Decode.field "error" Decode.string)

                    "scan.progress" ->
                        Decode.map2 ScanProgress
                            (Decode.field "scan_id" Decode.string)
                            (Decode.field "progress" Decode.int)

                    "pong" ->
                        Decode.map Pong (Decode.field "timestamp" timestampDecoder)

                    "error" ->
                        Decode.map WebSocketError (Decode.field "message" Decode.string)

                    _ ->
                        Decode.fail ("Unknown WebSocket message type: " ++ msgType)
            )



-- API Response Decoders


scansResponseDecoder : Decoder (List Scan)
scansResponseDecoder =
    Decode.field "scans" (Decode.list scanDecoder)


profilesResponseDecoder : Decoder (List ScanProfile)
profilesResponseDecoder =
    Decode.field "profiles" (Decode.list scanProfileDecoder)


scanResponseDecoder : Decoder Scan
scanResponseDecoder =
    Decode.field "scan" scanDecoder


profileResponseDecoder : Decoder ScanProfile
profileResponseDecoder =
    Decode.field "profile" scanProfileDecoder


resultResponseDecoder : Decoder ScanResult
resultResponseDecoder =
    Decode.field "result" scanResultDecoder
