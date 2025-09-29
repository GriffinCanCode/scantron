module Components.Notifications exposing (..)

import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (..)
import Types exposing (..)


view : List Notification -> (String -> msg) -> Html msg
view notifications dismissMsg =
    div [ class "notifications" ]
        (List.map (viewNotification dismissMsg) notifications)


viewNotification : (String -> msg) -> Notification -> Html msg
viewNotification dismissMsg notification =
    let
        notificationClass =
            "notification notification-" ++ notificationTypeToString notification.notificationType

        icon =
            case notification.notificationType of
                Success ->
                    "✅"

                Warning ->
                    "⚠️"

                Error ->
                    "❌"

                Info ->
                    "ℹ️"
    in
    div [ class notificationClass ]
        [ div [ class "notification-content" ]
            [ span [ class "notification-icon" ] [ text icon ]
            , span [ class "notification-message" ] [ text notification.message ]
            ]
        , button
            [ class "notification-dismiss"
            , onClick (dismissMsg notification.id)
            , type_ "button"
            ]
            [ text "×" ]
        ]


notificationTypeToString : NotificationType -> String
notificationTypeToString notificationType =
    case notificationType of
        Success ->
            "success"

        Warning ->
            "warning"

        Error ->
            "error"

        Info ->
            "info"
