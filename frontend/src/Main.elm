port module Main exposing (..)

import API
import Browser
import Components.Layout as Layout
import Components.Notifications as Notifications
import Dict exposing (Dict)
import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (..)
import Http
import Json.Decode as Decode
import Json.Encode
import Pages.Dashboard as Dashboard
import Pages.ProfileDetail as ProfileDetail
import Pages.ProfileList as ProfileList
import Pages.ScanDetail as ScanDetail
import Pages.ScanList as ScanList
import RemoteData exposing (RemoteData)
import Time
import Types exposing (..)
import Types.Decoders as Decoders



-- PORTS


port websocketMessage : (String -> msg) -> Sub msg



-- GSAP Animation Ports


port triggerPageTransition : String -> Cmd msg


port triggerTextReveal : { selector : String, options : Json.Encode.Value } -> Cmd msg


port refreshAnimations : () -> Cmd msg


port animateIn : { selector : String, options : Json.Encode.Value } -> Cmd msg


port animateOut : { selector : String, options : Json.Encode.Value } -> Cmd msg



-- Specialized port for profile animations


port animateProfiles : () -> Cmd msg



-- MAIN


main : Program () Model Msg
main =
    Browser.element
        { init = init
        , view = view
        , update = update
        , subscriptions = subscriptions
        }



-- MODEL


init : () -> ( Model, Cmd Msg )
init _ =
    let
        model =
            { scans = RemoteData.Loading
            , profiles = RemoteData.Loading
            , scanResults = Dict.empty
            , selectedScan = Nothing
            , selectedProfile = Nothing
            , currentView = Dashboard
            , notifications = []
            , websocketStatus = Disconnected
            , scanCreateForm = Types.initScanCreateForm
            }
    in
    ( model
    , Cmd.batch
        [ API.loadScans (httpResultToStringResult >> RemoteData.fromResult >> ScansLoaded)
        , API.loadProfiles (httpResultToStringResult >> RemoteData.fromResult >> ProfilesLoaded)

        -- Initialize animations on app start
        , triggerTextReveal
            { selector = ".animate-text"
            , options =
                Json.Encode.object
                    [ ( "animation", Json.Encode.string "slideUp" )
                    , ( "stagger", Json.Encode.float 0.05 )
                    , ( "delay", Json.Encode.float 0.5 )
                    ]
            }
        , animateIn
            { selector = ".animate-fade-in"
            , options =
                Json.Encode.object
                    [ ( "duration", Json.Encode.float 0.8 )
                    , ( "stagger", Json.Encode.float 0.15 )
                    , ( "delay", Json.Encode.float 0.3 )
                    ]
            }
        ]
    )



-- Helper Functions


httpResultToStringResult : Result Http.Error a -> Result String a
httpResultToStringResult result =
    case result of
        Ok value ->
            Ok value

        Err httpError ->
            Err (httpErrorToString httpError)


httpErrorToString : Http.Error -> String
httpErrorToString error =
    case error of
        Http.BadUrl url ->
            "Bad URL: " ++ url

        Http.Timeout ->
            "Request timeout"

        Http.NetworkError ->
            "Network error"

        Http.BadStatus status ->
            "HTTP " ++ String.fromInt status

        Http.BadBody msg ->
            "Bad response: " ++ msg



-- UPDATE


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        LoadScans ->
            ( { model | scans = RemoteData.Loading }
            , API.loadScans (httpResultToStringResult >> RemoteData.fromResult >> ScansLoaded)
            )

        LoadProfiles ->
            ( { model | profiles = RemoteData.Loading }
            , API.loadProfiles (httpResultToStringResult >> RemoteData.fromResult >> ProfilesLoaded)
            )

        LoadResult scanId ->
            ( { model | scanResults = Dict.insert scanId RemoteData.Loading model.scanResults }
            , API.loadResult scanId (httpResultToStringResult >> RemoteData.fromResult >> ResultLoaded scanId)
            )

        ScansLoaded remoteData ->
            ( { model | scans = remoteData }
            , Cmd.batch
                [ refreshAnimations ()
                , triggerTextReveal
                    { selector = ".animate-text"
                    , options =
                        Json.Encode.object
                            [ ( "animation", Json.Encode.string "slideUp" )
                            , ( "stagger", Json.Encode.float 0.03 )
                            ]
                    }
                ]
            )

        ResultLoaded scanId remoteData ->
            ( { model | scanResults = Dict.insert scanId remoteData model.scanResults }
            , Cmd.none
            )

        ProfilesLoaded remoteData ->
            ( { model | profiles = remoteData }
            , Cmd.batch
                [ refreshAnimations ()
                , animateProfiles ()
                , animateIn
                    { selector = ".animate-fade-in"
                    , options =
                        Json.Encode.object
                            [ ( "duration", Json.Encode.float 0.6 )
                            , ( "stagger", Json.Encode.float 0.1 )
                            ]
                    }
                ]
            )

        SelectScan scanId ->
            ( { model | selectedScan = scanId }
            , Cmd.none
            )

        SelectProfile profileId ->
            ( { model | selectedProfile = profileId }
            , Cmd.none
            )

        ChangeView newView ->
            case newView of
                ScanDetail scanId ->
                    let
                        needsLoading =
                            case Dict.get scanId model.scanResults of
                                Nothing ->
                                    True

                                Just RemoteData.NotAsked ->
                                    True

                                _ ->
                                    False

                        -- Animate page transition
                        animationCmd =
                            animateIn
                                { selector = ".scan-detail"
                                , options =
                                    Json.Encode.object
                                        [ ( "duration", Json.Encode.float 0.8 )
                                        , ( "ease", Json.Encode.string "back.out(1.7)" )
                                        ]
                                }
                    in
                    ( { model | currentView = newView }
                    , Cmd.batch
                        [ if needsLoading then
                            API.loadResult scanId (httpResultToStringResult >> RemoteData.fromResult >> ResultLoaded scanId)

                          else
                            Cmd.none
                        , animationCmd
                        ]
                    )

                _ ->
                    let
                        -- Animate page transition for other views
                        pageClass =
                            case newView of
                                Dashboard ->
                                    ".dashboard"

                                ScanList ->
                                    ".scan-list"

                                ProfileList ->
                                    ".profile-list"

                                ProfileDetail _ ->
                                    ".profile-detail"

                                ProfileCreate ->
                                    ".profile-create"

                                ScanCreate ->
                                    ".scan-create"

                                _ ->
                                    ".page-content"

                        animationCmd =
                            animateIn
                                { selector = pageClass
                                , options =
                                    Json.Encode.object
                                        [ ( "duration", Json.Encode.float 0.6 )
                                        , ( "ease", Json.Encode.string "power2.out" )
                                        ]
                                }
                    in
                    ( { model | currentView = newView }
                    , animationCmd
                    )

        CreateScan config ->
            ( model
            , API.createScan config (httpResultToStringResult >> handleCreateScanResult model)
            )

        StartScan scanId ->
            ( model
            , API.startScan scanId (httpResultToStringResult >> handleScanActionResult model "Scan started successfully")
            )

        StopScan scanId ->
            ( model
            , API.stopScan scanId (httpResultToStringResult >> handleScanActionResult model "Scan stopped successfully")
            )

        DeleteScan scanId ->
            ( model
            , API.deleteScan scanId (httpResultToStringResult >> handleDeleteScanResult model)
            )

        CreateProfile profile ->
            ( model
            , API.createProfile profile (httpResultToStringResult >> handleCreateProfileResult model)
            )

        UpdateProfile profile ->
            ( model
            , API.updateProfile profile (httpResultToStringResult >> handleUpdateProfileResult model)
            )

        DeleteProfile profileId ->
            ( model
            , API.deleteProfile profileId (httpResultToStringResult >> handleDeleteProfileResult model)
            )

        WebSocketMessage message ->
            handleWebSocketMessage model message

        DismissNotification notificationId ->
            ( { model | notifications = List.filter (.id >> (/=) notificationId) model.notifications }
            , Cmd.none
            )

        UpdateScanForm field value ->
            let
                currentForm =
                    model.scanCreateForm

                updatedForm =
                    updateScanFormField field value currentForm
            in
            ( { model | scanCreateForm = updatedForm }
            , Cmd.none
            )

        UpdateScanFormTargetType targetType ->
            let
                currentForm =
                    model.scanCreateForm

                updatedForm =
                    { currentForm | targetType = targetType }
            in
            ( { model | scanCreateForm = updatedForm }
            , Cmd.none
            )

        UpdateScanFormFollowSymlinks value ->
            let
                currentForm =
                    model.scanCreateForm

                updatedForm =
                    { currentForm | followSymlinks = value }
            in
            ( { model | scanCreateForm = updatedForm }
            , Cmd.none
            )

        SubmitScanForm ->
            case validateScanForm model.scanCreateForm model.profiles of
                Ok scanConfig ->
                    let
                        currentForm =
                            model.scanCreateForm

                        clearedForm =
                            { currentForm | errors = [] }
                    in
                    ( { model | scanCreateForm = clearedForm }
                    , API.createScan scanConfig (httpResultToStringResult >> handleCreateScanResult model)
                    )

                Err formErrors ->
                    let
                        currentForm =
                            model.scanCreateForm

                        errorForm =
                            { currentForm | errors = formErrors }
                    in
                    ( { model | scanCreateForm = errorForm }
                    , Cmd.none
                    )

        ResetScanForm ->
            ( { model | scanCreateForm = Types.initScanCreateForm }
            , Cmd.none
            )

        NoOp ->
            ( model, Cmd.none )



-- Scan Form Helper Functions


updateScanFormField : ScanFormField -> String -> ScanCreateForm -> ScanCreateForm
updateScanFormField field value form =
    case field of
        ProfileIdField ->
            { form | profileId = value }

        TargetPathField ->
            { form | targetPath = value }

        ParallelJobsField ->
            { form | parallelJobs = value }

        MaxDepthField ->
            { form | maxDepth = value }


validateScanForm : ScanCreateForm -> RemoteData String (List ScanProfile) -> Result (List String) ScanConfig
validateScanForm form profilesData =
    let
        errors =
            []

        -- Validate profile selection
        profileErrors =
            if String.isEmpty form.profileId then
                [ "Please select a scan profile" ]

            else
                case profilesData of
                    RemoteData.Success profiles ->
                        if List.any (\p -> p.id == form.profileId) profiles then
                            []

                        else
                            [ "Selected profile not found" ]

                    _ ->
                        [ "Profiles not loaded" ]

        -- Validate target path
        pathErrors =
            if String.isEmpty (String.trim form.targetPath) then
                [ "Please enter a target path" ]

            else
                []

        -- Validate numeric fields
        jobsErrors =
            case String.toInt form.parallelJobs of
                Just jobs ->
                    if jobs > 0 && jobs <= 32 then
                        []

                    else
                        [ "Parallel jobs must be between 1 and 32" ]

                Nothing ->
                    [ "Parallel jobs must be a valid number" ]

        depthErrors =
            case String.toInt form.maxDepth of
                Just depth ->
                    if depth > 0 && depth <= 100 then
                        []

                    else
                        [ "Max depth must be between 1 and 100" ]

                Nothing ->
                    [ "Max depth must be a valid number" ]

        allErrors =
            profileErrors ++ pathErrors ++ jobsErrors ++ depthErrors
    in
    if List.isEmpty allErrors then
        Ok (createScanConfig form)

    else
        Err allErrors


createScanConfig : ScanCreateForm -> ScanConfig
createScanConfig form =
    let
        scanId =
            "scan-" ++ String.fromInt (Time.posixToMillis (Time.millisToPosix 0))

        target =
            { targetType = form.targetType
            , path = String.trim form.targetPath
            , credentials = Nothing
            , options = Nothing
            }
    in
    { id = scanId
    , profileId = form.profileId
    , target = target
    , parallelJobs = String.toInt form.parallelJobs
    , maxDepth = String.toInt form.maxDepth
    , followSymlinks = Just form.followSymlinks
    , createdAt = Time.millisToPosix 0 -- Will be set by backend
    }


generateScanId : String
generateScanId =
    "scan-" ++ String.fromInt (Time.posixToMillis (Time.millisToPosix 0) // 1000)



-- WebSocket Message Handler


handleWebSocketMessage : Model -> String -> ( Model, Cmd Msg )
handleWebSocketMessage model message =
    case Decode.decodeString Decoders.webSocketMsgDecoder message of
        Ok wsMsg ->
            case wsMsg of
                Welcome _ ->
                    ( { model | websocketStatus = Connected }
                    , Cmd.none
                    )

                ScanStarted scanId ->
                    ( addNotification model ( Info, "Scan started: " ++ scanId )
                    , Cmd.batch
                        [ API.loadScans (httpResultToStringResult >> RemoteData.fromResult >> ScansLoaded)
                        , animateIn
                            { selector = ".notifications .animate-slide-left"
                            , options =
                                Json.Encode.object
                                    [ ( "duration", Json.Encode.float 0.5 )
                                    , ( "ease", Json.Encode.string "back.out(1.7)" )
                                    ]
                            }
                        ]
                    )

                ScanCompleted scanId ->
                    ( addNotification model ( Types.Success, "Scan completed: " ++ scanId )
                    , Cmd.batch
                        [ API.loadScans (httpResultToStringResult >> RemoteData.fromResult >> ScansLoaded)
                        , animateIn
                            { selector = ".notifications .animate-slide-left"
                            , options =
                                Json.Encode.object
                                    [ ( "duration", Json.Encode.float 0.6 )
                                    , ( "ease", Json.Encode.string "elastic.out(1, 0.3)" )
                                    ]
                            }
                        ]
                    )

                ScanFailed scanId error ->
                    ( addNotification model ( Error, "Scan failed: " ++ scanId ++ " - " ++ error )
                    , API.loadScans (httpResultToStringResult >> RemoteData.fromResult >> ScansLoaded)
                    )

                ScanProgress scanId progress ->
                    -- Could update progress indicator here
                    ( model, Cmd.none )

                Pong _ ->
                    ( model, Cmd.none )

                WebSocketError errorMsg ->
                    ( addNotification model ( Error, "WebSocket error: " ++ errorMsg )
                    , Cmd.none
                    )

        Err _ ->
            ( model, Cmd.none )



-- Helper Functions for API Results


handleCreateScanResult : Model -> Result String String -> Msg
handleCreateScanResult model result =
    case result of
        Ok scanId ->
            ChangeView (ScanDetail scanId)

        Err error ->
            addNotificationMsg model ( Error, "Failed to create scan: " ++ error )


handleScanActionResult : Model -> String -> Result String String -> Msg
handleScanActionResult model successMsg result =
    case result of
        Ok _ ->
            addNotificationMsg model ( Types.Success, successMsg )

        Err error ->
            addNotificationMsg model ( Error, "Operation failed: " ++ error )


handleDeleteScanResult : Model -> Result String String -> Msg
handleDeleteScanResult model result =
    case result of
        Ok _ ->
            LoadScans

        Err error ->
            addNotificationMsg model ( Error, "Failed to delete scan: " ++ error )


handleCreateProfileResult : Model -> Result String String -> Msg
handleCreateProfileResult model result =
    case result of
        Ok profileId ->
            ChangeView (ProfileDetail profileId)

        Err error ->
            addNotificationMsg model ( Error, "Failed to create profile: " ++ error )


handleUpdateProfileResult : Model -> Result String String -> Msg
handleUpdateProfileResult model result =
    case result of
        Ok _ ->
            LoadProfiles

        Err error ->
            addNotificationMsg model ( Error, "Failed to update profile: " ++ error )


handleDeleteProfileResult : Model -> Result String String -> Msg
handleDeleteProfileResult model result =
    case result of
        Ok _ ->
            LoadProfiles

        Err error ->
            addNotificationMsg model ( Error, "Failed to delete profile: " ++ error )



-- Notification Helpers


addNotification : Model -> ( NotificationType, String ) -> Model
addNotification model ( notificationType, message ) =
    let
        notification =
            { id = String.fromInt (List.length model.notifications)
            , message = message
            , notificationType = notificationType
            , timestamp = Time.millisToPosix 0 -- Will be updated with proper time
            }
    in
    { model | notifications = notification :: model.notifications }


addNotificationMsg : Model -> ( NotificationType, String ) -> Msg
addNotificationMsg model ( notificationType, message ) =
    NoOp



-- Simplified for now - would normally create proper notification
-- VIEW


view : Model -> Html Msg
view model =
    Layout.view model
        [ Notifications.view model.notifications DismissNotification
        , viewCurrentPage model
        ]


viewCurrentPage : Model -> Html Msg
viewCurrentPage model =
    case model.currentView of
        Dashboard ->
            Dashboard.view model

        ScanList ->
            ScanList.view model

        ScanDetail scanId ->
            ScanDetail.view model scanId

        ProfileList ->
            ProfileList.view model

        ProfileDetail profileId ->
            ProfileDetail.view model profileId

        ProfileCreate ->
            ProfileDetail.viewCreate model

        ScanCreate ->
            ScanDetail.viewCreate model



-- SUBSCRIPTIONS


subscriptions : Model -> Sub Msg
subscriptions model =
    Sub.batch
        [ websocketMessage WebSocketMessage
        ]
