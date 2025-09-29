module Pages.ScanDetail exposing (..)

import Dict exposing (Dict)
import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (..)
import RemoteData exposing (RemoteData)
import Types exposing (..)


view : Model -> ScanId -> Html Msg
view model scanId =
    case getScanResult model scanId of
        Just result ->
            viewScanResults model scanId result

        Nothing ->
            viewLoadingOrError model scanId


viewScanResults : Model -> ScanId -> ScanResult -> Html Msg
viewScanResults model scanId result =
    let
        matchesByPattern =
            groupMatchesByPattern result.matches

        patternSummaries =
            createPatternSummaries matchesByPattern
    in
    div [ class "scan-detail-page" ]
        [ viewHeader scanId result.stats
        , viewSummaryCards patternSummaries result.stats
        , viewDetailedResults matchesByPattern
        ]


viewHeader : ScanId -> ScanStats -> Html Msg
viewHeader scanId stats =
    div [ class "scan-header" ]
        [ div [ class "header-content" ]
            [ h2 [ class "scan-title" ]
                [ text "📊 Scan Results"
                , span [ class "scan-id" ] [ text (" • " ++ String.left 8 scanId) ]
                ]
            , div [ class "header-actions" ]
                [ button [ class "btn btn-secondary", onClick (ChangeView ScanList) ]
                    [ text "← Back to Scans" ]
                , button [ class "btn btn-primary" ]
                    [ text "📤 Export Results" ]
                ]
            ]
        , viewQuickStats stats
        ]


viewQuickStats : ScanStats -> Html Msg
viewQuickStats stats =
    div [ class "quick-stats" ]
        [ div [ class "stat-item" ]
            [ div [ class "stat-value" ] [ text (String.fromInt stats.matchesFound) ]
            , div [ class "stat-label" ] [ text "Issues Found" ]
            ]
        , div [ class "stat-item" ]
            [ div [ class "stat-value" ] [ text (String.fromInt stats.filesScanned) ]
            , div [ class "stat-label" ] [ text "Files Scanned" ]
            ]
        , div [ class "stat-item" ]
            [ div [ class "stat-value" ] [ text (String.fromFloat (toFloat stats.durationMs / 1000) ++ "s") ]
            , div [ class "stat-label" ] [ text "Scan Duration" ]
            ]
        ]


viewSummaryCards : List PatternSummary -> ScanStats -> Html Msg
viewSummaryCards summaries stats =
    div [ class "summary-section" ]
        [ h3 [ class "section-title" ] [ text "🎯 Issues by Category" ]
        , div [ class "summary-cards" ]
            (List.map viewSummaryCard summaries)
        ]


viewSummaryCard : PatternSummary -> Html Msg
viewSummaryCard summary =
    div [ class ("summary-card priority-" ++ getPriorityLevel summary.patternName) ]
        [ div [ class "card-header" ]
            [ div [ class "pattern-icon" ] [ text (getPatternIcon summary.patternName) ]
            , div [ class "pattern-info" ]
                [ h4 [ class "pattern-name" ] [ text (formatPatternName summary.patternName) ]
                , div [ class "pattern-description" ] [ text (getPatternDescription summary.patternName) ]
                ]
            ]
        , div [ class "card-metrics" ]
            [ div [ class "metric" ]
                [ span [ class "metric-value" ] [ text (String.fromInt summary.count) ]
                , span [ class "metric-label" ] [ text "Issues" ]
                ]
            , div [ class "metric" ]
                [ span [ class "metric-value" ] [ text (String.fromInt summary.fileCount) ]
                , span [ class "metric-label" ] [ text "Files" ]
                ]
            ]
        ]


viewDetailedResults : Dict String (List Match) -> Html Msg
viewDetailedResults matchesByPattern =
    div [ class "detailed-results" ]
        [ h3 [ class "section-title" ] [ text "🔍 Detailed Findings" ]
        , div [ class "results-container" ]
            (Dict.toList matchesByPattern
                |> List.sortBy (\( pattern, matches ) -> -(List.length matches))
                |> List.map viewPatternGroup
            )
        ]


viewPatternGroup : ( String, List Match ) -> Html Msg
viewPatternGroup ( patternName, matches ) =
    div [ class ("pattern-group priority-" ++ getPriorityLevel patternName) ]
        [ div [ class "pattern-group-header" ]
            [ div [ class "group-title" ]
                [ span [ class "pattern-icon" ] [ text (getPatternIcon patternName) ]
                , h4 [] [ text (formatPatternName patternName) ]
                , span [ class "match-count" ] [ text ("(" ++ String.fromInt (List.length matches) ++ ")") ]
                ]
            , button [ class "btn btn-sm btn-secondary collapse-btn" ]
                [ text "−" ]
            ]
        , div [ class "pattern-matches" ]
            (List.take 10 matches |> List.map viewMatch)
        , if List.length matches > 10 then
            div [ class "show-more" ]
                [ button [ class "btn btn-link" ]
                    [ text ("Show " ++ String.fromInt (List.length matches - 10) ++ " more matches...") ]
                ]

          else
            text ""
        ]


viewMatch : Match -> Html Msg
viewMatch match =
    div [ class "match-item" ]
        [ div [ class "match-header" ]
            [ div [ class "file-info" ]
                [ span [ class "file-path" ] [ text (getFileName match.file) ]
                , span [ class "line-number" ] [ text (":" ++ String.fromInt match.line) ]
                ]
            , div [ class "match-actions" ]
                [ button [ class "btn btn-xs btn-ghost" ] [ text "📁 Open" ]
                , button [ class "btn btn-xs btn-ghost" ] [ text "❌ Ignore" ]
                ]
            ]
        , div [ class "match-content" ]
            [ pre [ class "code-block" ] [ text match.content ]
            ]
        , case match.context of
            Just context ->
                details [ class "context-details" ]
                    [ summary [] [ text "Show Context" ]
                    , div [ class "context-lines" ]
                        (context
                            |> List.indexedMap
                                (\i line ->
                                    div [ class "context-line" ]
                                        [ span [ class "line-num" ] [ text (String.fromInt (match.line - 3 + i)) ]
                                        , pre [ class "line-content" ] [ text line ]
                                        ]
                                )
                        )
                    ]

            Nothing ->
                text ""
        ]


viewLoadingOrError : Model -> ScanId -> Html Msg
viewLoadingOrError model scanId =
    div [ class "scan-detail-page" ]
        [ div [ class "page-header" ]
            [ h2 [ class "page-title" ] [ text ("Scan Details: " ++ scanId) ]
            , button [ class "btn btn-secondary", onClick (ChangeView ScanList) ]
                [ text "← Back to Scans" ]
            ]
        , div [ class "loading-container" ]
            [ div [ class "loading-spinner" ] []
            , text "Loading scan results..."
            ]
        ]



-- Helper Functions


getScanResult : Model -> ScanId -> Maybe ScanResult
getScanResult model scanId =
    case Dict.get scanId model.scanResults of
        Just (RemoteData.Success result) ->
            Just result

        _ ->
            Nothing


groupMatchesByPattern : List Match -> Dict String (List Match)
groupMatchesByPattern matches =
    matches
        |> List.foldr
            (\match acc ->
                Dict.update match.patternName
                    (\maybeMatches ->
                        case maybeMatches of
                            Just existingMatches ->
                                Just (match :: existingMatches)

                            Nothing ->
                                Just [ match ]
                    )
                    acc
            )
            Dict.empty


type alias PatternSummary =
    { patternName : String
    , count : Int
    , fileCount : Int
    }


createPatternSummaries : Dict String (List Match) -> List PatternSummary
createPatternSummaries matchesByPattern =
    Dict.toList matchesByPattern
        |> List.map
            (\( patternName, matches ) ->
                { patternName = patternName
                , count = List.length matches
                , fileCount =
                    matches
                        |> List.map .file
                        |> List.foldr
                            (\file acc ->
                                if List.member file acc then
                                    acc

                                else
                                    file :: acc
                            )
                            []
                        |> List.length
                }
            )
        |> List.sortBy (\summary -> -summary.count)


getPriorityLevel : String -> String
getPriorityLevel patternName =
    case patternName of
        "hardcoded-secrets" ->
            "critical"

        "sql-injection-risk" ->
            "high"

        "deprecated-functions" ->
            "high"

        "empty-catch" ->
            "medium"

        "console-debug" ->
            "low"

        "todo-fixme" ->
            "info"

        _ ->
            "medium"


getPatternIcon : String -> String
getPatternIcon patternName =
    case patternName of
        "hardcoded-secrets" ->
            "🔐"

        "console-debug" ->
            "🐛"

        "todo-fixme" ->
            "📝"

        "sql-injection-risk" ->
            "💉"

        "deprecated-functions" ->
            "⚠️"

        "empty-catch" ->
            "🕳️"

        _ ->
            "🔍"


formatPatternName : String -> String
formatPatternName patternName =
    patternName
        |> String.split "-"
        |> List.map (\word -> String.left 1 word |> String.toUpper |> (\first -> first ++ String.dropLeft 1 word))
        |> String.join " "


getPatternDescription : String -> String
getPatternDescription patternName =
    case patternName of
        "hardcoded-secrets" ->
            "Sensitive data exposed in source code"

        "console-debug" ->
            "Debug statements that should be removed"

        "todo-fixme" ->
            "Code comments indicating incomplete work"

        "sql-injection-risk" ->
            "Potential SQL injection vulnerabilities"

        "deprecated-functions" ->
            "Usage of deprecated or dangerous functions"

        "empty-catch" ->
            "Error handling that hides exceptions"

        _ ->
            "Code quality issue found"


getFileName : String -> String
getFileName filePath =
    filePath
        |> String.split "/"
        |> List.reverse
        |> List.head
        |> Maybe.withDefault filePath


viewCreate : Model -> Html Msg
viewCreate model =
    div [ class "scan-create-page" ]
        [ div [ class "page-header" ]
            [ h2 [ class "page-title" ] [ text "🔍 Create New Scan" ]
            , button
                [ class "btn btn-secondary"
                , onClick (ChangeView ScanList)
                ]
                [ text "← Back to Scans" ]
            ]
        , div [ class "scan-create-container" ]
            [ viewScanCreateForm model
            , viewScanPreview model
            ]
        ]


viewScanCreateForm : Model -> Html Msg
viewScanCreateForm model =
    let
        form =
            model.scanCreateForm
    in
    div [ class "scan-create-form" ]
        [ div [ class "form-section" ]
            [ h3 [ class "section-title" ] [ text "📋 Scan Configuration" ]
            , viewFormErrors form.errors
            , div [ class "form-grid" ]
                [ viewProfileSelector model.profiles form.profileId
                , viewTargetTypeSelector form.targetType
                ]
            ]
        , div [ class "form-section" ]
            [ h3 [ class "section-title" ] [ text "🎯 Scan Target" ]
            , viewTargetConfiguration form
            ]
        , div [ class "form-section" ]
            [ h3 [ class "section-title" ] [ text "⚙️ Advanced Options" ]
            , viewAdvancedOptions form
            ]
        , div [ class "form-actions" ]
            [ button
                [ class "btn btn-secondary"
                , onClick ResetScanForm
                ]
                [ text "🔄 Reset Form" ]
            , button
                [ class "btn btn-primary"
                , onClick SubmitScanForm
                , disabled (not (isFormValid model))
                ]
                [ text "🚀 Create Scan" ]
            ]
        ]


viewFormErrors : List String -> Html Msg
viewFormErrors errors =
    if List.isEmpty errors then
        text ""

    else
        div [ class "form-errors" ]
            [ div [ class "error-title" ] [ text "⚠️ Please fix the following errors:" ]
            , ul [ class "error-list" ]
                (List.map (\error -> li [] [ text error ]) errors)
            ]


viewProfileSelector : RemoteData String (List ScanProfile) -> String -> Html Msg
viewProfileSelector profilesData selectedProfileId =
    div [ class "form-group" ]
        [ label [ class "form-label" ] [ text "Scan Profile *" ]
        , case profilesData of
            RemoteData.Success profiles ->
                select
                    [ class "form-select"
                    , onInput (UpdateScanForm ProfileIdField)
                    , value selectedProfileId
                    ]
                    (option [ value "" ] [ text "Select a profile..." ]
                        :: List.map viewProfileOption profiles
                    )

            RemoteData.Loading ->
                div [ class "form-loading" ] [ text "Loading profiles..." ]

            RemoteData.Failure error ->
                div [ class "form-error" ] [ text ("Error loading profiles: " ++ error) ]

            RemoteData.NotAsked ->
                div [ class "form-error" ] [ text "Profiles not loaded" ]
        , div [ class "form-help" ] [ text "Choose the profile that defines what to scan for" ]
        ]


viewProfileOption : ScanProfile -> Html Msg
viewProfileOption profile =
    option [ value profile.id ]
        [ text
            (profile.name
                ++ (case profile.description of
                        Just desc ->
                            " - " ++ desc

                        Nothing ->
                            ""
                   )
            )
        ]


viewTargetTypeSelector : TargetType -> Html Msg
viewTargetTypeSelector selectedType =
    div [ class "form-group" ]
        [ label [ class "form-label" ] [ text "Target Type *" ]
        , div [ class "radio-group" ]
            [ viewTargetTypeOption Local "🗂️ Local Files" selectedType
            , viewTargetTypeOption Git "🌿 Git Repository" selectedType
            , viewTargetTypeOption Docker "🐳 Docker Container" selectedType
            , viewTargetTypeOption SSH "🔗 SSH Remote" selectedType
            , viewTargetTypeOption S3 "☁️ AWS S3 Bucket" selectedType
            ]
        , div [ class "form-help" ] [ text "Select where your code is located" ]
        ]


viewTargetTypeOption : TargetType -> String -> TargetType -> Html Msg
viewTargetTypeOption targetType labelText selectedType =
    label [ class "radio-option" ]
        [ input
            [ type_ "radio"
            , name "targetType"
            , checked (targetType == selectedType)
            , onCheck (\_ -> UpdateScanFormTargetType targetType)
            ]
            []
        , span [ class "radio-label" ] [ text labelText ]
        ]


viewTargetConfiguration : ScanCreateForm -> Html Msg
viewTargetConfiguration form =
    div [ class "target-config" ]
        [ div [ class "form-group" ]
            [ label [ class "form-label" ] [ text (getTargetPathLabel form.targetType) ]
            , input
                [ class "form-input"
                , type_ "text"
                , placeholder (getTargetPathPlaceholder form.targetType)
                , value form.targetPath
                , onInput (UpdateScanForm TargetPathField)
                ]
                []
            , div [ class "form-help" ] [ text (getTargetPathHelp form.targetType) ]
            ]
        , viewTargetSpecificFields form.targetType
        ]


viewTargetSpecificFields : TargetType -> Html Msg
viewTargetSpecificFields targetType =
    case targetType of
        Git ->
            div [ class "target-specific" ]
                [ div [ class "form-note" ]
                    [ text "💡 For private repositories, ensure SSH keys or credentials are configured"
                    ]
                ]

        Docker ->
            div [ class "target-specific" ]
                [ div [ class "form-note" ]
                    [ text "🔍 Scans the filesystem of the specified Docker container"
                    ]
                ]

        SSH ->
            div [ class "target-specific" ]
                [ div [ class "form-note" ]
                    [ text "🔐 SSH credentials must be configured separately"
                    ]
                ]

        S3 ->
            div [ class "target-specific" ]
                [ div [ class "form-note" ]
                    [ text "☁️ AWS credentials must be configured for S3 access"
                    ]
                ]

        Local ->
            text ""


viewAdvancedOptions : ScanCreateForm -> Html Msg
viewAdvancedOptions form =
    div [ class "advanced-options" ]
        [ div [ class "form-grid" ]
            [ div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Parallel Jobs" ]
                , input
                    [ class "form-input"
                    , type_ "number"
                    , Html.Attributes.min "1"
                    , Html.Attributes.max "32"
                    , value form.parallelJobs
                    , onInput (UpdateScanForm ParallelJobsField)
                    ]
                    []
                , div [ class "form-help" ] [ text "Number of parallel scanning threads (1-32)" ]
                ]
            , div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Max Depth" ]
                , input
                    [ class "form-input"
                    , type_ "number"
                    , Html.Attributes.min "1"
                    , Html.Attributes.max "100"
                    , value form.maxDepth
                    , onInput (UpdateScanForm MaxDepthField)
                    ]
                    []
                , div [ class "form-help" ] [ text "Maximum directory depth to scan (1-100)" ]
                ]
            ]
        , div [ class "form-group" ]
            [ label [ class "checkbox-label" ]
                [ input
                    [ type_ "checkbox"
                    , checked form.followSymlinks
                    , onCheck UpdateScanFormFollowSymlinks
                    ]
                    []
                , span [ class "checkbox-text" ] [ text "Follow symbolic links" ]
                ]
            , div [ class "form-help" ] [ text "Enable to follow symbolic links during scanning (may increase scan time)" ]
            ]
        ]


viewScanPreview : Model -> Html Msg
viewScanPreview model =
    let
        form =
            model.scanCreateForm

        selectedProfile =
            getSelectedProfile model.profiles form.profileId
    in
    div [ class "scan-preview" ]
        [ h3 [ class "preview-title" ] [ text "📊 Scan Preview" ]
        , case selectedProfile of
            Just profile ->
                div [ class "preview-content" ]
                    [ viewPreviewSection "Profile"
                        [ text ("📋 " ++ profile.name)
                        , br [] []
                        , text (String.fromInt (List.length profile.patterns) ++ " patterns")
                        ]
                    , viewPreviewSection "Target"
                        [ text (getTargetTypeDisplay form.targetType)
                        , br [] []
                        , text
                            (if String.isEmpty form.targetPath then
                                "Not specified"

                             else
                                form.targetPath
                            )
                        ]
                    , viewPreviewSection "Options"
                        [ text ("⚡ " ++ form.parallelJobs ++ " parallel jobs")
                        , br [] []
                        , text ("📏 Max depth: " ++ form.maxDepth)
                        , br [] []
                        , text
                            (if form.followSymlinks then
                                "🔗 Following symlinks"

                             else
                                "🚫 Not following symlinks"
                            )
                        ]
                    ]

            Nothing ->
                div [ class "preview-placeholder" ]
                    [ text "Select a profile to see scan preview" ]
        ]


viewPreviewSection : String -> List (Html Msg) -> Html Msg
viewPreviewSection title content =
    div [ class "preview-section" ]
        [ div [ class "preview-label" ] [ text title ]
        , div [ class "preview-value" ] content
        ]



-- Helper Functions for Form


getTargetPathLabel : TargetType -> String
getTargetPathLabel targetType =
    case targetType of
        Local ->
            "Local Path *"

        Git ->
            "Git Repository URL *"

        Docker ->
            "Container Name/ID *"

        SSH ->
            "SSH Connection String *"

        S3 ->
            "S3 Bucket Path *"


getTargetPathPlaceholder : TargetType -> String
getTargetPathPlaceholder targetType =
    case targetType of
        Local ->
            "/path/to/your/project"

        Git ->
            "https://github.com/user/repo.git"

        Docker ->
            "container-name or container-id"

        SSH ->
            "user@hostname:/path/to/project"

        S3 ->
            "s3://bucket-name/path/"


getTargetPathHelp : TargetType -> String
getTargetPathHelp targetType =
    case targetType of
        Local ->
            "Absolute or relative path to the directory or file to scan"

        Git ->
            "HTTPS or SSH URL of the Git repository to clone and scan"

        Docker ->
            "Name or ID of the Docker container to scan"

        SSH ->
            "SSH connection string in format user@host:/path"

        S3 ->
            "S3 bucket and path to scan (requires AWS credentials)"


getTargetTypeDisplay : TargetType -> String
getTargetTypeDisplay targetType =
    case targetType of
        Local ->
            "🗂️ Local Files"

        Git ->
            "🌿 Git Repository"

        Docker ->
            "🐳 Docker Container"

        SSH ->
            "🔗 SSH Remote"

        S3 ->
            "☁️ AWS S3 Bucket"


getSelectedProfile : RemoteData String (List ScanProfile) -> String -> Maybe ScanProfile
getSelectedProfile profilesData profileId =
    case profilesData of
        RemoteData.Success profiles ->
            List.filter (\p -> p.id == profileId) profiles |> List.head

        _ ->
            Nothing


isFormValid : Model -> Bool
isFormValid model =
    let
        form =
            model.scanCreateForm
    in
    not (String.isEmpty form.profileId)
        && not (String.isEmpty (String.trim form.targetPath))
        && (String.toInt form.parallelJobs |> Maybe.map (\j -> j > 0 && j <= 32) |> Maybe.withDefault False)
        && (String.toInt form.maxDepth |> Maybe.map (\d -> d > 0 && d <= 100) |> Maybe.withDefault False)
