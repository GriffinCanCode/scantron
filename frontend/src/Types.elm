module Types exposing (..)

import Dict exposing (Dict)
import Json.Decode as Decode
import Json.Encode as Encode
import RemoteData exposing (RemoteData)
import Time



-- IDs


type alias ScanId =
    String


type alias ProfileId =
    String



-- Scan Status


type ScanStatus
    = Pending
    | Running
    | Completed
    | Failed
    | Stopped



-- Pattern Definition


type alias Pattern =
    { name : String
    , regex : String
    , flags : Maybe (List String)
    , description : Maybe String
    }



-- Data Extractor


type ExtractorType
    = Yaml
    | Json
    | Env
    | Ini
    | Xml


type alias Extractor =
    { extractorType : ExtractorType
    , path : String
    , key : Maybe String
    }



-- File Filter


type alias FileFilter =
    { extensions : Maybe (List String)
    , excludePatterns : Maybe (List String)
    , includePatterns : Maybe (List String)
    , maxSize : Maybe Int
    }



-- Scan Profile


type alias ScanProfile =
    { id : ProfileId
    , name : String
    , description : Maybe String
    , patterns : List Pattern
    , extractors : Maybe (List Extractor)
    , fileFilter : FileFilter
    , createdAt : Time.Posix
    , updatedAt : Time.Posix
    }



-- Scan Target


type TargetType
    = Local
    | Git
    | Docker
    | SSH
    | S3


type alias ScanTarget =
    { targetType : TargetType
    , path : String
    , credentials : Maybe Encode.Value
    , options : Maybe Encode.Value
    }



-- Scan Configuration


type alias ScanConfig =
    { id : ScanId
    , profileId : ProfileId
    , target : ScanTarget
    , parallelJobs : Maybe Int
    , maxDepth : Maybe Int
    , followSymlinks : Maybe Bool
    , createdAt : Time.Posix
    }



-- Match Result


type alias Match =
    { file : String
    , line : Int
    , column : Int
    , patternName : String
    , content : String
    , context : Maybe (List String)
    }



-- Scan Statistics


type alias ScanStats =
    { filesScanned : Int
    , matchesFound : Int
    , durationMs : Int
    , errors : Maybe (List String)
    }



-- Scan Result


type alias ScanResult =
    { scanId : ScanId
    , matches : List Match
    , stats : ScanStats
    , completedAt : Time.Posix
    }



-- Full Scan with Status


type alias Scan =
    { config : ScanConfig
    , status : ScanStatus
    , result : Maybe ScanResult
    , error : Maybe String
    }



-- WebSocket Message Types


type WebSocketMsg
    = Welcome String
    | ScanStarted ScanId
    | ScanCompleted ScanId
    | ScanFailed ScanId String
    | ScanProgress ScanId Int
    | Pong Time.Posix
    | WebSocketError String



-- Scan Creation Form State


type alias ScanCreateForm =
    { profileId : String
    , targetType : TargetType
    , targetPath : String
    , parallelJobs : String
    , maxDepth : String
    , followSymlinks : Bool
    , errors : List String
    }


initScanCreateForm : ScanCreateForm
initScanCreateForm =
    { profileId = ""
    , targetType = Local
    , targetPath = ""
    , parallelJobs = "4"
    , maxDepth = "10"
    , followSymlinks = False
    , errors = []
    }



-- Application State


type alias Model =
    { scans : RemoteData String (List Scan)
    , profiles : RemoteData String (List ScanProfile)
    , scanResults : Dict.Dict ScanId (RemoteData String ScanResult)
    , selectedScan : Maybe ScanId
    , selectedProfile : Maybe ProfileId
    , currentView : View
    , notifications : List Notification
    , websocketStatus : WebSocketStatus
    , scanCreateForm : ScanCreateForm
    }


type View
    = Dashboard
    | ScanList
    | ScanDetail ScanId
    | ProfileList
    | ProfileDetail ProfileId
    | ProfileCreate
    | ScanCreate


type WebSocketStatus
    = Disconnected
    | Connecting
    | Connected
    | ConnectionError String


type alias Notification =
    { id : String
    , message : String
    , notificationType : NotificationType
    , timestamp : Time.Posix
    }


type NotificationType
    = Success
    | Warning
    | Error
    | Info



-- Messages


type Msg
    = LoadScans
    | LoadProfiles
    | LoadResult ScanId
    | ScansLoaded (RemoteData String (List Scan))
    | ProfilesLoaded (RemoteData String (List ScanProfile))
    | ResultLoaded ScanId (RemoteData String ScanResult)
    | SelectScan (Maybe ScanId)
    | SelectProfile (Maybe ProfileId)
    | ChangeView View
    | CreateScan ScanConfig
    | StartScan ScanId
    | StopScan ScanId
    | DeleteScan ScanId
    | CreateProfile ScanProfile
    | UpdateProfile ScanProfile
    | DeleteProfile ProfileId
    | WebSocketMessage String
    | DismissNotification String
    | UpdateScanForm ScanFormField String
    | UpdateScanFormTargetType TargetType
    | UpdateScanFormFollowSymlinks Bool
    | SubmitScanForm
    | ResetScanForm
    | NoOp


type ScanFormField
    = ProfileIdField
    | TargetPathField
    | ParallelJobsField
    | MaxDepthField
