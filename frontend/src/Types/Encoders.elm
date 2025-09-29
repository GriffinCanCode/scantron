module Types.Encoders exposing (..)

import Json.Encode as Encode
import Time
import Types exposing (..)



-- Basic Encoders


encodeScanStatus : ScanStatus -> Encode.Value
encodeScanStatus status =
    case status of
        Pending ->
            Encode.string "pending"

        Running ->
            Encode.string "running"

        Completed ->
            Encode.string "completed"

        Failed ->
            Encode.string "failed"

        Stopped ->
            Encode.string "stopped"


encodeExtractorType : ExtractorType -> Encode.Value
encodeExtractorType extractorType =
    case extractorType of
        Yaml ->
            Encode.string "yaml"

        Json ->
            Encode.string "json"

        Env ->
            Encode.string "env"

        Ini ->
            Encode.string "ini"

        Xml ->
            Encode.string "xml"


encodeTargetType : TargetType -> Encode.Value
encodeTargetType targetType =
    case targetType of
        Local ->
            Encode.string "local"

        Git ->
            Encode.string "git"

        Docker ->
            Encode.string "docker"

        SSH ->
            Encode.string "ssh"

        S3 ->
            Encode.string "s3"


encodeTimestamp : Time.Posix -> Encode.Value
encodeTimestamp time =
    Encode.int (Time.posixToMillis time)



-- Pattern Encoder


encodePattern : Pattern -> Encode.Value
encodePattern pattern =
    Encode.object
        [ ( "name", Encode.string pattern.name )
        , ( "regex", Encode.string pattern.regex )
        , ( "flags", encodeMaybe (Encode.list Encode.string) pattern.flags )
        , ( "description", encodeMaybe Encode.string pattern.description )
        ]



-- Extractor Encoder


encodeExtractor : Extractor -> Encode.Value
encodeExtractor extractor =
    Encode.object
        [ ( "type", encodeExtractorType extractor.extractorType )
        , ( "path", Encode.string extractor.path )
        , ( "key", encodeMaybe Encode.string extractor.key )
        ]



-- File Filter Encoder


encodeFileFilter : FileFilter -> Encode.Value
encodeFileFilter filter =
    Encode.object
        [ ( "extensions", encodeMaybe (Encode.list Encode.string) filter.extensions )
        , ( "exclude_patterns", encodeMaybe (Encode.list Encode.string) filter.excludePatterns )
        , ( "include_patterns", encodeMaybe (Encode.list Encode.string) filter.includePatterns )
        , ( "max_size", encodeMaybe Encode.int filter.maxSize )
        ]



-- Scan Profile Encoder


encodeScanProfile : ScanProfile -> Encode.Value
encodeScanProfile profile =
    Encode.object
        [ ( "id", Encode.string profile.id )
        , ( "name", Encode.string profile.name )
        , ( "description", encodeMaybe Encode.string profile.description )
        , ( "patterns", Encode.list encodePattern profile.patterns )
        , ( "extractors", encodeMaybe (Encode.list encodeExtractor) profile.extractors )
        , ( "file_filter", encodeFileFilter profile.fileFilter )
        , ( "created_at", encodeTimestamp profile.createdAt )
        , ( "updated_at", encodeTimestamp profile.updatedAt )
        ]



-- Scan Target Encoder


encodeScanTarget : ScanTarget -> Encode.Value
encodeScanTarget target =
    Encode.object
        [ ( "type", encodeTargetType target.targetType )
        , ( "path", Encode.string target.path )
        , ( "credentials", encodeMaybe identity target.credentials )
        , ( "options", encodeMaybe identity target.options )
        ]



-- Scan Config Encoder


encodeScanConfig : ScanConfig -> Encode.Value
encodeScanConfig config =
    Encode.object
        [ ( "id", Encode.string config.id )
        , ( "profile_id", Encode.string config.profileId )
        , ( "target", encodeScanTarget config.target )
        , ( "parallel_jobs", encodeMaybe Encode.int config.parallelJobs )
        , ( "max_depth", encodeMaybe Encode.int config.maxDepth )
        , ( "follow_symlinks", encodeMaybe Encode.bool config.followSymlinks )
        , ( "created_at", encodeTimestamp config.createdAt )
        ]



-- Match Encoder


encodeMatch : Match -> Encode.Value
encodeMatch match =
    Encode.object
        [ ( "file", Encode.string match.file )
        , ( "line", Encode.int match.line )
        , ( "column", Encode.int match.column )
        , ( "pattern_name", Encode.string match.patternName )
        , ( "content", Encode.string match.content )
        , ( "context", encodeMaybe (Encode.list Encode.string) match.context )
        ]



-- Scan Stats Encoder


encodeScanStats : ScanStats -> Encode.Value
encodeScanStats stats =
    Encode.object
        [ ( "files_scanned", Encode.int stats.filesScanned )
        , ( "matches_found", Encode.int stats.matchesFound )
        , ( "duration_ms", Encode.int stats.durationMs )
        , ( "errors", encodeMaybe (Encode.list Encode.string) stats.errors )
        ]



-- Scan Result Encoder


encodeScanResult : ScanResult -> Encode.Value
encodeScanResult result =
    Encode.object
        [ ( "scan_id", Encode.string result.scanId )
        , ( "matches", Encode.list encodeMatch result.matches )
        , ( "stats", encodeScanStats result.stats )
        , ( "completed_at", encodeTimestamp result.completedAt )
        ]



-- WebSocket Message Encoder


encodeWebSocketMsg : String -> String -> Encode.Value -> Encode.Value
encodeWebSocketMsg msgType channel payload =
    Encode.object
        [ ( "type", Encode.string msgType )
        , ( "channel", Encode.string channel )
        , ( "payload", payload )
        ]



-- Helper Functions


encodeMaybe : (a -> Encode.Value) -> Maybe a -> Encode.Value
encodeMaybe encoder maybe =
    case maybe of
        Nothing ->
            Encode.null

        Just value ->
            encoder value
