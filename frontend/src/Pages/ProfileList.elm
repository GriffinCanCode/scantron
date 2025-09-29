module Pages.ProfileList exposing (..)

import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (..)
import RemoteData exposing (RemoteData)
import Time
import Types exposing (..)


view : Model -> Html Msg
view model =
    div [ class "profile-list-page page-transition" ]
        [ div [ class "page-header" ]
            [ div [ class "page-header-content" ]
                [ h2 [ class "page-title" ] [ text "Scan Profiles" ]
                , p [ class "page-subtitle" ] [ text "Manage your scanning configurations and patterns" ]
                ]
            , div [ class "page-actions" ]
                [ button
                    [ class "btn btn-secondary"
                    , onClick LoadProfiles
                    ]
                    [ text "Refresh" ]
                , button
                    [ class "btn btn-primary"
                    , onClick (ChangeView ProfileCreate)
                    ]
                    [ text "New Profile" ]
                ]
            ]
        , viewProfileList model
        ]


viewProfileList : Model -> Html Msg
viewProfileList model =
    case model.profiles of
        RemoteData.Loading ->
            div [ class "loading-container" ]
                [ div [ class "loading-spinner" ] []
                , div [ class "loading-text" ] [ text "Loading profiles..." ]
                ]

        RemoteData.Failure error ->
            div [ class "error-container" ]
                [ div [ class "error-title" ] [ text "Failed to load profiles" ]
                , div [ class "error-message" ] [ text error ]
                , button [ class "btn btn-primary", onClick LoadProfiles ]
                    [ text "Retry" ]
                ]

        RemoteData.Success profiles ->
            if List.isEmpty profiles then
                viewEmptyState

            else
                viewProfilesContent profiles

        RemoteData.NotAsked ->
            div [] []


viewEmptyState : Html Msg
viewEmptyState =
    div [ class "empty-state" ]
        [ div [ class "empty-title" ] [ text "No profiles yet" ]
        , div [ class "empty-subtitle" ] [ text "Create your first scan profile to get started with automated code scanning" ]
        , button
            [ class "btn btn-primary btn-large"
            , onClick (ChangeView ProfileCreate)
            ]
            [ text "Create First Profile" ]
        ]


viewProfilesContent : List ScanProfile -> Html Msg
viewProfilesContent profiles =
    div [ class "profiles-content" ]
        [ viewProfilesStats profiles
        , viewProfilesGrid profiles
        ]


viewProfilesStats : List ScanProfile -> Html Msg
viewProfilesStats profiles =
    div [ class "profiles-stats" ]
        [ div [ class "stats-grid" ]
            [ viewProfileStatCard "Total Profiles" (List.length profiles |> String.fromInt)
            , viewProfileStatCard "Total Patterns" (getTotalPatternsCount profiles |> String.fromInt)
            , viewProfileStatCard "With Extractors" (getProfilesWithExtractorsCount profiles |> String.fromInt)
            , viewProfileStatCard "Recent" (getRecentProfilesCount profiles |> String.fromInt)
            ]
        ]


viewProfileStatCard : String -> String -> Html Msg
viewProfileStatCard title value =
    div [ class "stat-card glass-card" ]
        [ div [ class "stat-content" ]
            [ div [ class "stat-value" ] [ text value ]
            , div [ class "stat-title" ] [ text title ]
            ]
        ]


viewProfilesGrid : List ScanProfile -> Html Msg
viewProfilesGrid profiles =
    div [ class "profiles-grid" ]
        (List.map viewProfileCard profiles)


viewProfileCard : ScanProfile -> Html Msg
viewProfileCard profile =
    div [ class "profile-card glass-card animate-fade-in" ]
        [ div [ class "profile-card-header" ]
            [ div [ class "profile-info" ]
                [ h3 [ class "profile-name" ]
                    [ a
                        [ class "profile-name-link"
                        , onClick (ChangeView (ProfileDetail profile.id))
                        ]
                        [ text profile.name ]
                    ]
                , div [ class "profile-meta" ]
                    [ span [ class "profile-id" ] [ text (String.left 8 profile.id ++ "...") ]
                    , span [ class "profile-date" ] [ text (formatTimestamp profile.createdAt) ]
                    ]
                ]
            , div [ class "profile-actions-compact" ]
                [ viewProfileActions profile ]
            ]
        , div [ class "profile-card-content" ]
            [ div [ class "profile-description" ]
                [ case profile.description of
                    Just desc ->
                        p [] [ text (truncateText 120 desc) ]

                    Nothing ->
                        p [ class "text-muted" ] [ text "No description provided" ]
                ]
            , div [ class "profile-details-grid" ]
                [ div [ class "profile-detail-item" ]
                    [ div [ class "detail-label" ] [ text "Patterns" ]
                    , viewPatternsSummaryCompact profile.patterns
                    ]
                , div [ class "profile-detail-item" ]
                    [ div [ class "detail-label" ] [ text "File Filters" ]
                    , viewFileFilterSummaryCompact profile.fileFilter
                    ]
                ]
            ]
        ]


viewPatternsSummaryCompact : List Pattern -> Html Msg
viewPatternsSummaryCompact patterns =
    let
        count =
            List.length patterns
    in
    div [ class "detail-value" ]
        [ div [ class "count-badge" ] [ text (String.fromInt count) ]
        , div [ class "detail-text" ]
            [ text
                (if count == 1 then
                    "pattern"

                 else
                    "patterns"
                )
            ]
        ]


viewFileFilterSummaryCompact : FileFilter -> Html Msg
viewFileFilterSummaryCompact filter =
    let
        extensionsCount =
            filter.extensions |> Maybe.map List.length |> Maybe.withDefault 0

        excludesCount =
            filter.excludePatterns |> Maybe.map List.length |> Maybe.withDefault 0

        includesCount =
            filter.includePatterns |> Maybe.map List.length |> Maybe.withDefault 0

        totalFilters =
            extensionsCount
                + excludesCount
                + includesCount
                + (if filter.maxSize /= Nothing then
                    1

                   else
                    0
                  )
    in
    div [ class "detail-value" ]
        [ if totalFilters > 0 then
            div []
                [ div [ class "count-badge" ] [ text (String.fromInt totalFilters) ]
                , div [ class "detail-text" ]
                    [ text
                        (if totalFilters == 1 then
                            "filter"

                         else
                            "filters"
                        )
                    ]
                ]

          else
            div [ class "detail-text text-muted" ] [ text "none" ]
        ]


viewProfileActions : ScanProfile -> Html Msg
viewProfileActions profile =
    div [ class "profile-actions" ]
        [ button
            [ class "btn btn-icon btn-primary"
            , onClick (ChangeView ScanCreate)
            , title "Create scan with this profile"
            ]
            [ text "▶" ]
        , button
            [ class "btn btn-icon btn-secondary"
            , onClick (ChangeView (ProfileDetail profile.id))
            , title "View and edit profile"
            ]
            [ text "✎" ]
        , button
            [ class "btn btn-icon btn-danger"
            , onClick (DeleteProfile profile.id)
            , title "Delete this profile"
            ]
            [ text "×" ]
        ]



-- Helper Functions


getTotalPatternsCount : List ScanProfile -> Int
getTotalPatternsCount profiles =
    profiles
        |> List.map (.patterns >> List.length)
        |> List.sum


getProfilesWithExtractorsCount : List ScanProfile -> Int
getProfilesWithExtractorsCount profiles =
    profiles
        |> List.filter
            (\profile ->
                case profile.extractors of
                    Just extractors ->
                        not (List.isEmpty extractors)

                    Nothing ->
                        False
            )
        |> List.length


getRecentProfilesCount : List ScanProfile -> Int
getRecentProfilesCount profiles =
    let
        -- Consider profiles created in the last 7 days as "recent"
        weekAgo =
            Time.millisToPosix (Time.posixToMillis (Time.millisToPosix 0) - (7 * 24 * 60 * 60 * 1000))
    in
    profiles
        |> List.filter (\profile -> Time.posixToMillis profile.createdAt > Time.posixToMillis weekAgo)
        |> List.length


formatTimestamp : Time.Posix -> String
formatTimestamp time =
    -- Simplified formatting - in a real app you'd use a proper date library
    let
        millis =
            Time.posixToMillis time

        date =
            millis // (1000 * 60 * 60 * 24)

        now =
            Time.posixToMillis (Time.millisToPosix 0) // (1000 * 60 * 60 * 24)

        daysDiff =
            now - date
    in
    if daysDiff == 0 then
        "Today"

    else if daysDiff == 1 then
        "Yesterday"

    else if daysDiff < 7 then
        String.fromInt daysDiff ++ " days ago"

    else
        String.fromInt (daysDiff // 7) ++ " weeks ago"


formatFileSize : Int -> String
formatFileSize bytes =
    if bytes < 1024 then
        String.fromInt bytes ++ "B"

    else if bytes < 1024 * 1024 then
        String.fromInt (bytes // 1024) ++ "KB"

    else if bytes < 1024 * 1024 * 1024 then
        String.fromInt (bytes // (1024 * 1024)) ++ "MB"

    else
        String.fromInt (bytes // (1024 * 1024 * 1024)) ++ "GB"


truncateText : Int -> String -> String
truncateText maxLength text =
    if String.length text <= maxLength then
        text

    else
        String.left (maxLength - 3) text ++ "..."
