module API exposing (..)

import Http
import Json.Decode as Decode
import Json.Encode as Encode
import Types exposing (..)
import Types.Decoders as Decoders
import Types.Encoders as Encoders



-- API Configuration


apiBaseUrl : String
apiBaseUrl =
    "/api/v1"



-- Scan Operations


loadScans : (Result Http.Error (List Scan) -> msg) -> Cmd msg
loadScans msg =
    Http.get
        { url = apiBaseUrl ++ "/scans"
        , expect = Http.expectJson msg Decoders.scansResponseDecoder
        }


loadScan : ScanId -> (Result Http.Error Scan -> msg) -> Cmd msg
loadScan scanId msg =
    Http.get
        { url = apiBaseUrl ++ "/scans/" ++ scanId
        , expect = Http.expectJson msg Decoders.scanResponseDecoder
        }


createScan : ScanConfig -> (Result Http.Error String -> msg) -> Cmd msg
createScan config msg =
    Http.post
        { url = apiBaseUrl ++ "/scans"
        , body = Http.jsonBody (Encoders.encodeScanConfig config)
        , expect = Http.expectJson msg (Decode.field "scan_id" Decode.string)
        }


startScan : ScanId -> (Result Http.Error String -> msg) -> Cmd msg
startScan scanId msg =
    Http.post
        { url = apiBaseUrl ++ "/scans/" ++ scanId ++ "/start"
        , body = Http.emptyBody
        , expect = Http.expectJson msg (Decode.field "message" Decode.string)
        }


stopScan : ScanId -> (Result Http.Error String -> msg) -> Cmd msg
stopScan scanId msg =
    Http.post
        { url = apiBaseUrl ++ "/scans/" ++ scanId ++ "/stop"
        , body = Http.emptyBody
        , expect = Http.expectJson msg (Decode.field "message" Decode.string)
        }


deleteScan : ScanId -> (Result Http.Error String -> msg) -> Cmd msg
deleteScan scanId msg =
    Http.request
        { method = "DELETE"
        , headers = []
        , url = apiBaseUrl ++ "/scans/" ++ scanId
        , body = Http.emptyBody
        , expect = Http.expectJson msg (Decode.field "message" Decode.string)
        , timeout = Nothing
        , tracker = Nothing
        }



-- Profile Operations


loadProfiles : (Result Http.Error (List ScanProfile) -> msg) -> Cmd msg
loadProfiles msg =
    Http.get
        { url = apiBaseUrl ++ "/profiles"
        , expect = Http.expectJson msg Decoders.profilesResponseDecoder
        }


loadProfile : ProfileId -> (Result Http.Error ScanProfile -> msg) -> Cmd msg
loadProfile profileId msg =
    Http.get
        { url = apiBaseUrl ++ "/profiles/" ++ profileId
        , expect = Http.expectJson msg Decoders.profileResponseDecoder
        }


createProfile : ScanProfile -> (Result Http.Error String -> msg) -> Cmd msg
createProfile profile msg =
    Http.post
        { url = apiBaseUrl ++ "/profiles"
        , body = Http.jsonBody (Encoders.encodeScanProfile profile)
        , expect = Http.expectJson msg (Decode.field "profile_id" Decode.string)
        }


updateProfile : ScanProfile -> (Result Http.Error String -> msg) -> Cmd msg
updateProfile profile msg =
    Http.request
        { method = "PUT"
        , headers = []
        , url = apiBaseUrl ++ "/profiles/" ++ profile.id
        , body = Http.jsonBody (Encoders.encodeScanProfile profile)
        , expect = Http.expectJson msg (Decode.field "message" Decode.string)
        , timeout = Nothing
        , tracker = Nothing
        }


deleteProfile : ProfileId -> (Result Http.Error String -> msg) -> Cmd msg
deleteProfile profileId msg =
    Http.request
        { method = "DELETE"
        , headers = []
        , url = apiBaseUrl ++ "/profiles/" ++ profileId
        , body = Http.emptyBody
        , expect = Http.expectJson msg (Decode.field "message" Decode.string)
        , timeout = Nothing
        , tracker = Nothing
        }



-- Result Operations


loadResult : ScanId -> (Result Http.Error ScanResult -> msg) -> Cmd msg
loadResult scanId msg =
    Http.get
        { url = apiBaseUrl ++ "/results/" ++ scanId
        , expect = Http.expectJson msg Decoders.resultResponseDecoder
        }


exportResult : ScanId -> String -> String
exportResult scanId format =
    apiBaseUrl ++ "/results/" ++ scanId ++ "/export?format=" ++ format



-- Error Handling


httpErrorToString : Http.Error -> String
httpErrorToString error =
    case error of
        Http.BadUrl url ->
            "Bad URL: " ++ url

        Http.Timeout ->
            "Request timed out"

        Http.NetworkError ->
            "Network error - check your connection"

        Http.BadStatus status ->
            "Server error: " ++ String.fromInt status

        Http.BadBody body ->
            "Invalid response format: " ++ body
