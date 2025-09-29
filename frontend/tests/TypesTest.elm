module TypesTest exposing (..)

import Expect
import Json.Decode as Decode
import Test exposing (..)
import Time
import Types exposing (..)
import Types.Decoders as Decoders
import Types.Encoders as Encoders


suite : Test
suite =
    describe "Types Module Tests"
        [ describe "JSON Encoding/Decoding"
            [ test "ScanStatus encoding/decoding roundtrip" <|
                \_ ->
                    let
                        status =
                            Running

                        encoded =
                            Encoders.encodeScanStatus status

                        decoded =
                            Decode.decodeValue Decoders.scanStatusDecoder encoded
                    in
                    Expect.equal decoded (Ok Running)
            , test "ExtractorType encoding/decoding roundtrip" <|
                \_ ->
                    let
                        extractorType =
                            Yaml

                        encoded =
                            Encoders.encodeExtractorType extractorType

                        decoded =
                            Decode.decodeValue Decoders.extractorTypeDecoder encoded
                    in
                    Expect.equal decoded (Ok Yaml)
            , test "TargetType encoding/decoding roundtrip" <|
                \_ ->
                    let
                        targetType =
                            Local

                        encoded =
                            Encoders.encodeTargetType targetType

                        decoded =
                            Decode.decodeValue Decoders.targetTypeDecoder encoded
                    in
                    Expect.equal decoded (Ok Local)
            ]
        , describe "Pattern Creation"
            [ test "Create basic pattern" <|
                \_ ->
                    let
                        pattern =
                            { name = "test-pattern"
                            , regex = "test.*pattern"
                            , flags = Nothing
                            , description = Just "A test pattern"
                            }
                    in
                    Expect.equal pattern.name "test-pattern"
            , test "Pattern with flags" <|
                \_ ->
                    let
                        pattern =
                            { name = "case-insensitive"
                            , regex = "password"
                            , flags = Just [ "i", "g" ]
                            , description = Nothing
                            }
                    in
                    Expect.equal pattern.flags (Just [ "i", "g" ])
            ]
        , describe "File Filter Creation"
            [ test "Create file filter with extensions" <|
                \_ ->
                    let
                        filter =
                            { extensions = Just [ "js", "ts", "elm" ]
                            , excludePatterns = Nothing
                            , includePatterns = Nothing
                            , maxSize = Nothing
                            }
                    in
                    Expect.equal filter.extensions (Just [ "js", "ts", "elm" ])
            , test "Create comprehensive file filter" <|
                \_ ->
                    let
                        filter =
                            { extensions = Just [ "py" ]
                            , excludePatterns = Just [ "test_*", "*_test.py" ]
                            , includePatterns = Just [ "src/**" ]
                            , maxSize = Just 1000000
                            }
                    in
                    Expect.all
                        [ \f -> Expect.equal f.extensions (Just [ "py" ])
                        , \f -> Expect.equal f.maxSize (Just 1000000)
                        ]
                        filter
            ]
        , describe "Scan Target Creation"
            [ test "Create local scan target" <|
                \_ ->
                    let
                        target =
                            { targetType = Local
                            , path = "/home/user/projects"
                            , credentials = Nothing
                            , options = Nothing
                            }
                    in
                    Expect.all
                        [ \t -> Expect.equal t.targetType Local
                        , \t -> Expect.equal t.path "/home/user/projects"
                        ]
                        target
            , test "Create Git scan target" <|
                \_ ->
                    let
                        target =
                            { targetType = Git
                            , path = "https://github.com/user/repo.git"
                            , credentials = Nothing
                            , options = Nothing
                            }
                    in
                    Expect.equal target.targetType Git
            ]
        ]
