@ou @ou_vle @qtype @qtype_recordrtc @_switch_window @javascript
Feature: Picture-in-Picture launcher on screen-recording widgets
  As a student
  In order to keep the recording controls to hand while presenting another application
  I need a floating Picture-in-Picture launcher on screen-recording questions
  Which must never appear, and must never break the existing recording flow, in a browser that does not support it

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
    And the following "questions" exist:
      | questioncategory | qtype     | name                              | template    |
      | Test questions   | recordrtc | Record audio question             | audio       |
      | Test questions   | recordrtc | Record screen question            | screen      |
      | Test questions   | recordrtc | Record screen and video question  | screenvideo |
      | Test questions   | recordrtc | Record customav question          | customav    |

  Scenario: The PiP launcher is offered for a screen-only recording widget
    When I am on the "Record screen question" "core_question > preview" page logged in as teacher
    Then "Open floating controls" "button" should exist

  Scenario: The PiP launcher is offered for a screen-and-video recording widget
    When I am on the "Record screen and video question" "core_question > preview" page logged in as teacher
    Then "Open floating controls" "button" should exist

  Scenario: The PiP launcher is not offered for a plain audio recording widget
    When I am on the "Record audio question" "core_question > preview" page logged in as teacher
    Then "Open floating controls" "button" should not exist

  Scenario: Only the screen widget of a mixed (customav) question is offered the PiP launcher
    When I am on the "Record customav question" "core_question > preview" page logged in as teacher
    Then "//*[@data-widget-name='action']//button[@data-pip-launcher]" "xpath_element" should exist
    And "//*[@data-widget-name='development']//button[@data-pip-launcher]" "xpath_element" should not exist
    And "//*[@data-widget-name='installation']//button[@data-pip-launcher]" "xpath_element" should not exist
    And "//*[@data-widget-name='user_experience']//button[@data-pip-launcher]" "xpath_element" should not exist

  Scenario: The PiP launcher stays hidden and disabled, and recording still works, in a browser without Picture-in-Picture support
    Given the following config values are set as admin:
      | behaviour | immediatefeedback | question_preview |
      | history   | shown             | question_preview |
    When I am on the "Record screen and video question" "core_question > preview" page logged in as teacher
    Then "//button[@data-pip-launcher and @hidden and @disabled]" "xpath_element" should exist
    And "teacher" has recorded "moodle-screen.webm" as "screen-video" into input "recording" of the record RTC question
    And I press "Submit and finish"
    Then "Download recording.webm" "link" should exist
