@ou @ou_vle @qtype @qtype_recordrtc @javascript
Feature: Test the Single screen-recording with video fourth recording mode
  As a teacher
  In order to let students submit a combined screen and webcam recording
  I need the Single screen-recording with video mode to be available for both single and multiple-widget questions

  Background:
    Given the following "users" exist:
      | username | firstname | lastname | email               |
      | teacher  | Mark      | Allright | teacher@example.com |
    And the following "courses" exist:
      | fullname | shortname | category |
      | Course 1 | C1        | 0        |
    And the following "course enrolments" exist:
      | user    | course | role           |
      | teacher | C1     | editingteacher |
    And the following "question categories" exist:
      | contextlevel | reference | name           |
      | Course       | C1        | Test questions |

  Scenario: Single screen-recording with video is available alongside the other single recording modes
    Given I am on the "Course 1" "core_question > course question bank" page logged in as teacher
    When I press "Create a new question ..."
    And I set the field "item_qtype_recordrtc" to "1"
    And I click on "Add" "button" in the "Choose a question type to add" "dialogue"
    Then I set the field "Type of recording" to "Single audio"
    And I set the field "Type of recording" to "Single video"
    And I set the field "Type of recording" to "Single screen-recording"
    And I set the field "Type of recording" to "Single screen-recording with video"
    And the field "Type of recording" matches value "screen-video"

  Scenario: The screen-recording with video placeholder template is shown consistently with the other widget templates
    Given I am on the "Course 1" "core_question > course question bank" page logged in as teacher
    And I press "Create a new question ..."
    And I set the field "item_qtype_recordrtc" to "1"
    And I click on "Add" "button" in the "Choose a question type to add" "dialogue"
    When I set the field "Type of recording" to "Multiple widgets"
    Then "//input[@value=\"[[recorder1:audio:2m00s]]\"]" "xpath_element" should exist
    And "//input[@value=\"[[recorder2:video:1m30s]]\"]" "xpath_element" should exist
    And "//input[@value=\"[[recorder3:screen:1m30s]]\"]" "xpath_element" should exist
    And "//input[@value=\"[[recorder4:screen-video:1m30s]]\"]" "xpath_element" should exist

  Scenario: A multiple widgets question mixing every widget type, including screen-recording with video, saves one file per widget
    Given I am on the "Course 1" "core_question > course question bank" page logged in as teacher
    When I add a "item_qtype_recordrtc" question filling the form with:
      | Question name     | AV question with screen-video widget                                                                        |
      | Type of recording | Multiple widgets                                                                                            |
      | Question text     | Voice [[voice:audio]] Face [[face:video]] Slides [[slides:screen]] Screen with webcam [[demo:screen-video]] |
    Then "AV question with screen-video widget" "table_row" should exist
    And the following config values are set as admin:
      | behaviour | immediatefeedback | question_preview |
      | history   | shown             | question_preview |
    And I am on the "AV question with screen-video widget" "core_question > preview" page logged in as teacher
    And "//span[@data-media-type='screen-video' and @data-widget-name='demo']" "xpath_element" should exist
    And "teacher" has recorded "moodle-tim.ogg" as "audio" into input "voice" of the record RTC question
    And "teacher" has recorded "moodle-screen.webm" as "video" into input "face" of the record RTC question
    And "teacher" has recorded "moodle-screen.webm" as "screen" into input "slides" of the record RTC question
    And "teacher" has recorded "moodle-screen.webm" as "screen-video" into input "demo" of the record RTC question
    And I press "Submit and finish"
    And "Download voice.ogg" "link" should exist
    And "Download face.webm" "link" should exist
    And "Download slides.webm" "link" should exist
    And "Download demo.webm" "link" should exist
    And I should see "Saved: voice.ogg, face.webm, slides.webm, demo.webm"

  Scenario: Existing recording modes continue to work unaffected by the screen-recording with video mode
    Given the following config values are set as admin:
      | behaviour | immediatefeedback | question_preview |
      | history   | shown             | question_preview |
    And I am on the "Course 1" "core_question > course question bank" page logged in as teacher
    And I add a "item_qtype_recordrtc" question filling the form with:
      | Question name | Record video only question          |
      | Question text | <p>Please record a short video.</p> |
      | id_mediatype  | video                               |
    And I add a "item_qtype_recordrtc" question filling the form with:
      | Question name | Record screen only question       |
      | Question text | <p>Please record your screen.</p> |
      | id_mediatype  | screen                            |
    When I am on the "Record video only question" "core_question > preview" page logged in as teacher
    And "teacher" has recorded "moodle-screen.webm" as "video" into input "recording" of the record RTC question
    And I press "Submit and finish"
    Then "Download recording.webm" "link" should exist
    And I am on the "Record screen only question" "core_question > preview" page logged in as teacher
    And "teacher" has recorded "moodle-screen.webm" as "screen" into input "recording" of the record RTC question
    And I press "Submit and finish"
    And "Download recording.webm" "link" should exist

  @_file_upload
  Scenario: A screen-recording with video question can be exported and re-imported
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    |
      | Test questions   | recordrtc | Record screen and video question | screenvideo |
    When I am on the "Course 1" "core_question > course question export" page logged in as teacher
    And I set the field "id_format_xml" to "1"
    And I press "Export questions to file"
    Then following "click here" should download a file that:
      | Has mimetype                 | text/xml                         |
      | Contains text in xml element | Record screen and video question |
      | Contains text in xml element | screen-video                     |
    And I log out
    And I am on the "Course 1" "core_question > course question import" page logged in as teacher
    And I set the field "id_format_xml" to "1"
    And I upload "question/type/recordrtc/tests/fixtures/screenvideo-question.xml" file to "Import" filemanager
    And I press "id_submitbutton"
    And I should see "Parsing questions from import file."
    And I should see "Importing 1 questions from file"
    And I should see "Please record your screen and webcam."
    And I press "Continue"
    And I choose "Edit question" action for "Record screen and video question" in the question bank
    And the field "Type of recording" matches value "screen-video"

  @_file_upload
  Scenario: A multiple widgets question containing a screen-recording with video placeholder can be imported
    Given I am on the "Course 1" "core_question > course question import" page logged in as teacher
    When I set the field "id_format_xml" to "1"
    And I upload "question/type/recordrtc/tests/fixtures/customav-screenvideo-question.xml" file to "Import" filemanager
    And I press "id_submitbutton"
    Then I should see "Parsing questions from import file."
    And I should see "Importing 1 questions from file"
    And I should see "Demonstration: [[demo:screen-video:45s]]"
    And I press "Continue"
    And I am on the "Record mixed screen-video question" "core_question > preview" page logged in as teacher
    And "//span[@data-media-type='audio' and @data-widget-name='intro']" "xpath_element" should exist
    And "//span[@data-media-type='screen-video' and @data-widget-name='demo' and @data-max-recording-duration='45']" "xpath_element" should exist

  Scenario: The screen-recording with video widget shows its own start button and the question time limit
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    |
      | Test questions   | recordrtc | Record screen and video question | screenvideo |
    When I am on the "Record screen and video question" "core_question > preview" page logged in as teacher
    Then I should see "Please record your screen and webcam."
    And "//span[@data-media-type='screen-video' and @data-state='new' and @data-max-recording-duration='30']" "xpath_element" should exist
    And "//span[@data-media-type='screen-video']//button[contains(normalize-space(.), 'Start screen and camera recording')]" "xpath_element" should exist
    And "//span[@data-media-type='screen-video']//span[contains(@class, 'qtype_recordrtc-no-recording-placeholder')][normalize-space(.)='No recording']" "xpath_element" should exist

  Scenario: After saving a screen-recording with video response the widget offers to re-record
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    |
      | Test questions   | recordrtc | Record screen and video question | screenvideo |
    And the following config values are set as admin:
      | behaviour | immediatefeedback | question_preview |
      | history   | shown             | question_preview |
    When I am on the "Record screen and video question" "core_question > preview" page logged in as teacher
    And "teacher" has recorded "moodle-screen.webm" as "screen-video" into input "recording" of the record RTC question
    # Use the preview page Save (not the question's own Save), so the question stays editable.
    And I press "id_save_question_preview"
    Then "//span[@data-media-type='screen-video' and @data-state='recorded']" "xpath_element" should exist
    And "//span[@data-media-type='screen-video']//button[contains(normalize-space(.), 'Re-record')]" "xpath_element" should exist
    And "//span[@data-media-type='screen-video']//button[contains(normalize-space(.), 'Start screen and camera recording')]" "xpath_element" should not exist
    And I press "Submit and finish"
    And "Download recording.webm" "link" should exist

  Scenario: The pause button is only rendered on a screen-recording with video widget when pausing is allowed
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    | allowpausing |
      | Test questions   | recordrtc | Screen and video with pausing    | screenvideo | 1            |
      | Test questions   | recordrtc | Screen and video without pausing | screenvideo | 0            |
    When I am on the "Screen and video with pausing" "core_question > preview" page logged in as teacher
    Then "//span[@data-media-type='screen-video']//button[@data-pause]" "xpath_element" should exist
    And I am on the "Screen and video without pausing" "core_question > preview" page logged in as teacher
    And "//span[@data-media-type='screen-video']//button[@data-pause]" "xpath_element" should not exist

  Scenario: Submitting a screen-recording with video question without a recording is marked as not answered
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    |
      | Test questions   | recordrtc | Record screen and video question | screenvideo |
    When I am on the "Record screen and video question" "core_question > preview" page logged in as teacher
    Then I should see "Please record your screen and webcam."
    And I press "Save"
    And I should see "Not yet answered"
    And I press "Submit and finish"
    And I should see "Not answered"
    And I should see "I hope you have shown it clearly."
    And I should see "No recording"
    And "Download recording.webm" "link" should not exist

  Scenario: Download options can be hidden in screen-recording with video questions
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    |
      | Test questions   | recordrtc | Record screen and video question | screenvideo |
    And the following "permission overrides" exist:
      | capability                         | permission | role           | contextlevel | reference |
      | qtype/recordrtc:downloadrecordings | Prevent    | editingteacher | System       |           |
    And the following config values are set as admin:
      | behaviour | immediatefeedback | question_preview |
      | history   | shown             | question_preview |
    When I am on the "Record screen and video question" "core_question > preview" page logged in as teacher
    And "teacher" has recorded "moodle-screen.webm" as "screen-video" into input "recording" of the record RTC question
    And I press "Submit and finish"
    Then "Download recording.webm" "link" should not exist
    And "//span[contains(@class, 'qtype_recordrtc-screen-video-widget')]//video[@controlslist]" "xpath_element" should exist

  Scenario: Invalid screen-recording with video placeholders are reported in a multiple widgets question
    Given I am on the "Course 1" "core_question > course question bank" page logged in as teacher
    And I press "Create a new question ..."
    And I set the field "item_qtype_recordrtc" to "1"
    And I click on "Add" "button" in the "Choose a question type to add" "dialogue"
    When I set the following fields to these values:
      | Question name     | Invalid screen-video placeholders    |
      | Type of recording | Multiple widgets                     |
      | Question text     | [[voice:audio]] [[demo:screenvideo]] |
    And I press "Update the form"
    Then I should see "Widget type ‘screenvideo’ is not valid."
    And I set the field "Question text" to "[[demo:screen-video]] [[demo:audio]]"
    And I press "Update the form"
    And I should see "‘demo’ has been used more than once. Each name must be different."
    And I set the field "Question text" to "[[demo:screen-video:06m]]"
    And I press "Update the form"
    And I should see "Maximum video screen recording duration cannot be greater than 300 seconds."
    And I set the field "Question text" to "[[demo:screen-video:45s]]"
    And I press "Update the form"
    And I should see "The form was updated. You can add per-input feedback below."
    And I press "id_submitbutton"
    And "Invalid screen-video placeholders" "table_row" should exist

  Scenario: Placeholders are not allowed with the single screen-recording with video mode
    Given I am on the "Course 1" "core_question > course question bank" page logged in as teacher
    When I add a "item_qtype_recordrtc" question filling the form with:
      | Question name | Screen-video with placeholder       |
      | Question text | Please record [[demo:screen-video]] |
      | id_mediatype  | screen-video                        |
    Then I should see "You cannot use placeholders with Recording type Single screen-recording with video."
    And I set the field "Question text" to "<p>Please record your screen and webcam.</p>"
    And I press "id_submitbutton"
    And "Screen-video with placeholder" "table_row" should exist

  Scenario: The maximum recording duration of a screen-recording with video question is validated against the screen limit
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    |
      | Test questions   | recordrtc | Record screen and video question | screenvideo |
    When I am on the "Record screen and video question" "core_question > edit" page logged in as teacher
    And I set the following fields to these values:
      | Question name                  | Edited screen and video question |
      | id_timelimitinseconds_number   | 6                                |
      | id_timelimitinseconds_timeunit | minutes                          |
    And I press "id_submitbutton"
    Then I should see "Maximum recording duration cannot be greater than 5 mins."
    And I set the following fields to these values:
      | id_timelimitinseconds_number   | 0       |
      | id_timelimitinseconds_timeunit | seconds |
    And I press "id_submitbutton"
    And I should see "Maximum recording duration must be greater than 0."
    And I set the following fields to these values:
      | id_timelimitinseconds_number   | 5       |
      | id_timelimitinseconds_timeunit | minutes |
    And I press "id_submitbutton"
    And "Edited screen and video question" "table_row" should exist

  Scenario: A screen-recording with video response can be self-rated and self-commented
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    | canselfrate | canselfcomment |
      | Test questions   | recordrtc | Record screen and video question | screenvideo | 1           | 1              |
    And the following config values are set as admin:
      | behaviour | immediatefeedback | question_preview |
      | history   | shown             | question_preview |
    When I am on the "Record screen and video question" "core_question > preview" page logged in as teacher
    And "teacher" has recorded "moodle-screen.webm" as "screen-video" into input "recording" of the record RTC question
    And I click on "Save" "button" in the "Please record your screen and webcam." "question"
    Then I should see "I hope you have shown it clearly."
    And I should see "Submit: recording.webm"
    And I click on "Rated 4 stars" "icon"
    And I set the following fields to these values:
      | Comment | Clear demonstration. |
    And I click on "Save" "button" in the "Please record your screen and webcam." "question"
    And I should see "Self-assessed 4 stars with comment: Clear demonstration."

  Scenario: A teacher can review a student's screen-recording with video quiz attempt
    Given the following "users" exist:
      | username | firstname | lastname |
      | student1 | Student   | One      |
    And the following "course enrolments" exist:
      | user     | course | role    |
      | student1 | C1     | student |
    And the following "questions" exist:
      | questioncategory | qtype     | name                             | template    |
      | Test questions   | recordrtc | Record screen and video question | screenvideo |
    And the following "activities" exist:
      | activity | name   | course | idnumber | preferredbehaviour |
      | quiz     | Quiz 1 | C1     | quiz1    | deferredfeedback   |
    And quiz "Quiz 1" contains the following questions:
      | question                         | page |
      | Record screen and video question | 1    |
    When I am on the "Quiz 1" "mod_quiz > View" page logged in as "student1"
    And I press "Attempt quiz"
    And "//span[@data-media-type='screen-video' and @data-widget-name='recording']" "xpath_element" should exist
    And "student1" has recorded "moodle-screen.webm" as "screen-video" into input "recording" of the record RTC question
    And I press "Finish attempt ..."
    And I press "Submit all and finish"
    And I click on "Submit all and finish" "button" in the "Submit all your answers and finish?" "dialogue"
    And I log out
    And I am on the "Quiz 1 > student1 > Attempt 1" "mod_quiz > Attempt review" page logged in as "teacher"
    Then "Download recording.webm" "link" should exist
    And "//span[contains(@class, 'qtype_recordrtc-screen-video-widget')]//video" "xpath_element" should exist

  Scenario: Duplicating a screen-recording with video question keeps the recording mode
    Given the following "questions" exist:
      | questioncategory | qtype     | name                             | template    |
      | Test questions   | recordrtc | Record screen and video question | screenvideo |
    And I am on the "Course 1" "core_question > course question bank" page logged in as teacher
    When I choose "Duplicate" action for "Record screen and video question" in the question bank
    Then the field "Question name" matches value "Record screen and video question (copy)"
    And the field "Type of recording" matches value "screen-video"
    And I press "id_submitbutton"
    And "Record screen and video question (copy)" "table_row" should exist
    And I choose "Edit question" action for "Record screen and video question (copy)" in the question bank
    And the field "Type of recording" matches value "screen-video"
