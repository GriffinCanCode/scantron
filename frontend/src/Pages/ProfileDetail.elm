module Pages.ProfileDetail exposing (..)

import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (..)
import Types exposing (..)


view : Model -> ProfileId -> Html Msg
view model profileId =
    div [ class "profile-detail-page" ]
        [ div [ class "page-header" ]
            [ h2 [ class "page-title" ] [ text ("Profile Details: " ++ profileId) ]
            , button
                [ class "btn btn-secondary"
                , onClick (ChangeView ProfileList)
                ]
                [ text "Back to Profiles" ]
            ]
        , div [ class "profile-detail-content" ]
            [ text "Profile detail view coming soon..." ]
        ]


viewCreate : Model -> Html Msg
viewCreate model =
    div [ class "profile-create-page" ]
        [ div [ class "page-header" ]
            [ h2 [ class "page-title" ] [ text "Create New Profile" ]
            , button
                [ class "btn btn-secondary"
                , onClick (ChangeView ProfileList)
                ]
                [ text "Back to Profiles" ]
            ]
        , div [ class "profile-create-form" ]
            [ text "Profile creation form coming soon..." ]
        ]
