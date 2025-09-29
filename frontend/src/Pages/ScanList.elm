module Pages.ScanList exposing (..)

import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (..)
import RemoteData exposing (RemoteData)
import Time
import Types exposing (..)


view : Model -> Html Msg
view model =
    div [ class "dashboard scan-list page-transition" ]
        [ div [ class "dashboard-content" ]
            [ div [ class "dashboard-header" ]
                [ h2 [ class "page-title" ] [ text "Scan History" ]
                , p [ class "page-subtitle" ] [ text "View and manage all your code scans" ]
                , div [ class "dashboard-actions" ]
                    [ button
                        [ class "btn btn-glass btn-secondary"
                        , onClick LoadScans
                        ]
                        [ text "Refresh" ]
                    , button
                        [ class "btn btn-glass btn-primary"
                        , onClick (ChangeView ScanCreate)
                        ]
                        [ text "New Scan" ]
                    ]
                ]
            , viewScanList model
            ]
        ]


viewScanList : Model -> Html Msg
viewScanList model =
    case model.scans of
        RemoteData.Loading ->
            div [ class "loading-container glass-container" ]
                [ div [ class "loading-spinner" ] []
                , div [ class "loading-text" ] [ text "Loading scan history..." ]
                ]

        RemoteData.Failure error ->
            div [ class "error-container glass-container" ]
                [ div [ class "error-title" ] [ text "Error" ]
                , div [ class "error-title" ] [ text "Failed to load scan history" ]
                , div [ class "error-message" ] [ text error ]
                , button [ class "btn btn-glass btn-primary", onClick LoadScans ]
                    [ text "Retry" ]
                ]

        RemoteData.Success scans ->
            if List.isEmpty scans then
                viewEmptyState

            else
                viewScanHistory scans

        RemoteData.NotAsked ->
            div [] []


viewEmptyState : Html Msg
viewEmptyState =
    div [ class "empty-state glass-container" ]
        [ div [ class "empty-title" ] [ text "No scan history yet" ]
        , div [ class "empty-subtitle" ] [ text "Start scanning your code to build your history" ]
        , button
            [ class "btn btn-glass btn-primary btn-large"
            , onClick (ChangeView ScanCreate)
            ]
            [ text "Start First Scan" ]
        ]


viewScanHistory : List Scan -> Html Msg
viewScanHistory scans =
    div [ class "scan-history-container" ]
        [ div [ class "history-timeline" ]
            (List.indexedMap viewHistoryCard scans)
        ]


viewHistoryCard : Int -> Scan -> Html Msg
viewHistoryCard index scan =
    div [ class "history-card-wrapper" ]
        [ div [ class "timeline-connector" ]
            [ div [ class "timeline-dot", class (getTimelineDotClass scan.status) ] []
            ]
        , div [ class ("history-card stat-card glass-card " ++ getStatusClass scan.status) ]
            [ div [ class "card-header" ]
                [ div [ class "scan-meta" ]
                    [ viewScanStatusBadge scan.status
                    , div [ class "scan-id" ]
                        [ a
                            [ class "scan-id-link"
                            , onClick (ChangeView (ScanDetail scan.config.id))
                            ]
                            [ text (String.left 8 scan.config.id ++ "...") ]
                        ]
                    ]
                , div [ class "card-actions" ]
                    [ viewScanActions scan ]
                ]
            , div [ class "card-content" ]
                [ div [ class "scan-target-info" ]
                    [ div [ class "target-label" ] [ text "Target" ]
                    , div [ class "target-type" ] [ text (targetTypeToString scan.config.target.targetType) ]
                    , div [ class "target-path" ] [ text scan.config.target.path ]
                    ]
                , div [ class "scan-details-grid" ]
                    [ div [ class "detail-item" ]
                        [ div [ class "detail-label" ] [ text "Profile" ]
                        , div [ class "detail-value" ] [ text scan.config.profileId ]
                        ]
                    , div [ class "detail-item" ]
                        [ div [ class "detail-label" ] [ text "Created" ]
                        , div [ class "detail-value" ] [ text (formatTimestamp scan.config.createdAt) ]
                        ]
                    , div [ class "detail-item" ]
                        [ div [ class "detail-label" ] [ text "Matches" ]
                        , div [ class "detail-value matches-count" ] [ text (getMatchesCountText scan) ]
                        ]
                    ]
                ]
            ]
        ]


viewScanStatusBadge : ScanStatus -> Html Msg
viewScanStatusBadge status =
    let
        ( statusClass, statusText ) =
            case status of
                Pending ->
                    ( "status-pending", "Pending" )

                Running ->
                    ( "status-running", "Running" )

                Completed ->
                    ( "status-completed", "Completed" )

                Failed ->
                    ( "status-failed", "Failed" )

                Stopped ->
                    ( "status-stopped", "Stopped" )
    in
    div [ class ("status-badge-minimal " ++ statusClass) ]
        [ span [ class "status-text" ] [ text statusText ]
        ]


viewScanActions : Scan -> Html Msg
viewScanActions scan =
    div [ class "scan-actions" ]
        [ case scan.status of
            Pending ->
                button
                    [ class "btn btn-glass btn-success"
                    , onClick (StartScan scan.config.id)
                    ]
                    [ text "Start" ]

            Running ->
                button
                    [ class "btn btn-glass btn-warning"
                    , onClick (StopScan scan.config.id)
                    ]
                    [ text "Stop" ]

            _ ->
                button
                    [ class "btn btn-glass btn-secondary"
                    , onClick (ChangeView (ScanDetail scan.config.id))
                    ]
                    [ text "View" ]
        , button
            [ class "btn btn-glass btn-danger"
            , onClick (DeleteScan scan.config.id)
            ]
            [ text "Delete" ]
        ]



-- Helper Functions


getTimelineDotClass : ScanStatus -> String
getTimelineDotClass status =
    case status of
        Pending ->
            "timeline-dot-pending"

        Running ->
            "timeline-dot-running"

        Completed ->
            "timeline-dot-completed"

        Failed ->
            "timeline-dot-failed"

        Stopped ->
            "timeline-dot-stopped"


getStatusClass : ScanStatus -> String
getStatusClass status =
    case status of
        Pending ->
            "status-pending"

        Running ->
            "status-running"

        Completed ->
            "status-completed"

        Failed ->
            "status-failed"

        Stopped ->
            "status-stopped"


targetTypeToString : TargetType -> String
targetTypeToString targetType =
    case targetType of
        Local ->
            "Local"

        Git ->
            "Git"

        Docker ->
            "Docker"

        SSH ->
            "SSH"

        S3 ->
            "S3"


formatTimestamp : Time.Posix -> String
formatTimestamp time =
    -- Simplified formatting - in a real app you'd use a proper date library
    String.fromInt (Time.posixToMillis time)


getMatchesCountText : Scan -> String
getMatchesCountText scan =
    case scan.result of
        Just result ->
            String.fromInt result.stats.matchesFound

        Nothing ->
            "-"
