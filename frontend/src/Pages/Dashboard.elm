module Pages.Dashboard exposing (..)

import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (..)
import Json.Encode
import RemoteData exposing (RemoteData)
import Types exposing (..)


view : Model -> Html Msg
view model =
    div [ class "dashboard page-transition" ]
        [ div [ class "scan-interface" ]
            [ div [ class "scan-header" ]
                [ h2 [ class "scan-title" ] [ text "Quick Scan" ]
                , p [ class "scan-subtitle" ] [ text "Select a profile and start scanning" ]
                ]
            , viewScanForm model
            , viewQuickLinks model
            ]
        ]


viewScanForm : Model -> Html Msg
viewScanForm model =
    let
        form =
            model.scanCreateForm
    in
    div [ class "scan-form" ]
        [ viewFormErrors form.errors
        , div [ class "form-section" ]
            [ h3 [ class "section-title" ] [ text "Scan Profile" ]
            , viewProfileSelector model.profiles form.profileId
            ]
        , div [ class "form-section" ]
            [ h3 [ class "section-title" ] [ text "Target Path" ]
            , viewTargetPathInput form
            ]
        , div [ class "form-section" ]
            [ h3 [ class "section-title" ] [ text "Options" ]
            , viewQuickOptions form
            ]
        , div [ class "form-actions" ]
            [ button
                [ class "btn btn-primary btn-large scan-now-btn"
                , onClick SubmitScanForm
                , disabled (not (isFormValid model))
                ]
                [ text "Scan Now" ]
            , button
                [ class "btn btn-secondary"
                , onClick (ChangeView ScanCreate)
                ]
                [ text "Advanced Options" ]
            ]
        ]


viewFormErrors : List String -> Html Msg
viewFormErrors errors =
    if List.isEmpty errors then
        text ""

    else
        div [ class "form-errors" ]
            [ div [ class "error-title" ] [ text "Please fix the following errors:" ]
            , ul [ class "error-list" ]
                (List.map (\error -> li [] [ text error ]) errors)
            ]


viewProfileSelector : RemoteData String (List ScanProfile) -> String -> Html Msg
viewProfileSelector profilesData selectedProfileId =
    div [ class "form-group" ]
        [ label [ class "form-label" ] [ text "Select Profile *" ]
        , case profilesData of
            RemoteData.Success profiles ->
                select
                    [ class "form-select"
                    , onInput (UpdateScanForm ProfileIdField)
                    , value selectedProfileId
                    ]
                    (option [ value "" ] [ text "Choose a scan profile..." ]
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
                ++ " ("
                ++ String.fromInt (List.length profile.patterns)
                ++ " patterns)"
            )
        ]


viewTargetPathInput : ScanCreateForm -> Html Msg
viewTargetPathInput form =
    div [ class "form-group" ]
        [ label [ class "form-label" ] [ text "Target Path *" ]
        , input
            [ class "form-input"
            , type_ "text"
            , placeholder "/path/to/your/code"
            , value form.targetPath
            , onInput (UpdateScanForm TargetPathField)
            ]
            []
        , div [ class "form-help" ] [ text "Enter the path to the directory or file you want to scan" ]
        ]


viewQuickOptions : ScanCreateForm -> Html Msg
viewQuickOptions form =
    div [ class "quick-options" ]
        [ div [ class "options-row" ]
            [ div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Parallel Jobs" ]
                , select
                    [ class "form-select"
                    , onInput (UpdateScanForm ParallelJobsField)
                    , value form.parallelJobs
                    ]
                    [ option [ value "1" ] [ text "1 job" ]
                    , option [ value "2" ] [ text "2 jobs" ]
                    , option [ value "4" ] [ text "4 jobs" ]
                    , option [ value "8" ] [ text "8 jobs" ]
                    ]
                ]
            , div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Max Depth" ]
                , select
                    [ class "form-select"
                    , onInput (UpdateScanForm MaxDepthField)
                    , value form.maxDepth
                    ]
                    [ option [ value "5" ] [ text "5 levels" ]
                    , option [ value "10" ] [ text "10 levels" ]
                    , option [ value "20" ] [ text "20 levels" ]
                    , option [ value "50" ] [ text "50 levels" ]
                    ]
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
            ]
        ]


viewQuickLinks : Model -> Html Msg
viewQuickLinks model =
    div [ class "quick-links" ]
        [ div [ class "quick-link", onClick (ChangeView ScanList) ]
            [ span [ class "quick-link-text" ] [ text "View Past Scans" ]
            ]
        , div [ class "quick-link", onClick (ChangeView ProfileList) ]
            [ span [ class "quick-link-text" ] [ text "Manage Profiles" ]
            ]
        , div [ class "quick-link", onClick (ChangeView ProfileCreate) ]
            [ span [ class "quick-link-text" ] [ text "Create Profile" ]
            ]
        ]



-- Helper Functions


isFormValid : Model -> Bool
isFormValid model =
    let
        form =
            model.scanCreateForm
    in
    not (String.isEmpty form.profileId) && not (String.isEmpty (String.trim form.targetPath))
