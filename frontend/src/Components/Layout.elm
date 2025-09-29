module Components.Layout exposing (..)

import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (..)
import Types exposing (..)


view : Model -> List (Html Msg) -> Html Msg
view model content =
    div [ class "app" ]
        [ viewHeader model
        , div [ class "main-content" ]
            [ viewSidebar model
            , div [ class "content page-transition" ] content
            ]
        ]


viewHeader : Model -> Html Msg
viewHeader model =
    header [ class "header" ]
        [ div [ class "header-brand" ]
            [ h1 [ class "brand-title" ] [ text "Scantron" ]
            , div [ class "brand-subtitle" ] [ text "Universal Code Scanner" ]
            ]
        , div [ class "header-actions" ]
            [ viewConnectionStatus model.websocketStatus
            , button [ class "btn btn-primary", onClick (ChangeView ScanCreate) ]
                [ text "New Scan" ]
            ]
        ]


viewSidebar : Model -> Html Msg
viewSidebar model =
    nav [ class "sidebar" ]
        [ ul [ class "nav-menu" ]
            [ viewNavItem Dashboard "Dashboard" "📊" (model.currentView == Dashboard)
            , viewNavItem ScanList "Scans" "🔍" (isCurrentScanView model.currentView)
            , viewNavItem ProfileList "Profiles" "⚙️" (isCurrentProfileView model.currentView)
            ]
        ]


viewNavItem : View -> String -> String -> Bool -> Html Msg
viewNavItem targetView label icon isActive =
    li [ class "nav-item" ]
        [ a
            [ class
                ("nav-link"
                    ++ (if isActive then
                            " active"

                        else
                            ""
                       )
                )
            , onClick (ChangeView targetView)
            , href "#"
            ]
            [ span [ class "nav-icon" ] [ text icon ]
            , span [ class "nav-label" ] [ text label ]
            ]
        ]


viewConnectionStatus : WebSocketStatus -> Html Msg
viewConnectionStatus status =
    let
        ( statusClass, statusText, statusIcon ) =
            case status of
                Connected ->
                    ( "status-connected", "Connected", "🟢" )

                Connecting ->
                    ( "status-connecting", "Connecting...", "🟡" )

                Disconnected ->
                    ( "status-disconnected", "Disconnected", "🔴" )

                ConnectionError _ ->
                    ( "status-error", "Connection Error", "❌" )
    in
    div [ class ("connection-status " ++ statusClass) ]
        [ span [ class "status-icon" ] [ text statusIcon ]
        , span [ class "status-text" ] [ text statusText ]
        ]



-- Helper Functions


isCurrentScanView : View -> Bool
isCurrentScanView currentView =
    case currentView of
        ScanList ->
            True

        ScanDetail _ ->
            True

        ScanCreate ->
            True

        _ ->
            False


isCurrentProfileView : View -> Bool
isCurrentProfileView currentView =
    case currentView of
        ProfileList ->
            True

        ProfileDetail _ ->
            True

        ProfileCreate ->
            True

        _ ->
            False
