@ou @ou_vle @qtype @qtype_recordrtc @javascript @editor_tiny @_file_upload
Feature: Files embedded in Record audio/video question feedback survive a cross-context bank move
  As a teacher
  In order to keep question content intact after reorganising question banks
  When I move a Record audio/video question to a question bank in a different context
  The files embedded in per-input feedback must be moved with it

  Background:
    Given the following "users" exist:
      | username | firstname | lastname | email                |
      | teacher1 | Teacher   | 1        | teacher1@example.com |
    And the following "courses" exist:
      | fullname | shortname | category |
      | Course 1 | C1        | 0        |
      | Course 2 | C2        | 0        |
    And the following "course enrolments" exist:
      | user     | course | role           |
      | teacher1 | C1     | editingteacher |
      | teacher1 | C2     | editingteacher |
    And the following "activities" exist:
      | activity | name            | course | idnumber |
      | qbank    | Question bank 2 | C2     | qbank2   |
    And the following "question categories" exist:
      | contextlevel    | reference | name            |
      | Course          | C1        | Test questions  |
      | Activity module | qbank2    | Target category |
    And the following "questions" exist:
      | questioncategory | qtype     | name          | template |
      | Test questions   | recordrtc | RecordRTC-001 | customav |

  Scenario: Files embedded in per-input feedback of a Record audio question are moved when the question is moved to a different context
    Given I am on the "RecordRTC-001" "core_question > edit" page logged in as teacher1
    And I expand all fieldsets
    And I expand all toolbars for the "Feedback for 'development'" TinyMCE editor
    And I click on the "Image" button for the "Feedback for 'development'" TinyMCE editor
    And I click on "Browse repositories" "button" in the "Insert image" "dialogue"
    And I upload "lib/editor/tiny/tests/behat/fixtures/moodle-logo.png" to the file picker for TinyMCE
    And I set the field "How would you describe this image to someone who cannot see it?" to "Feedback image"
    And I click on "Save" "button" in the "Image details" "dialogue"
    And I press "id_submitbutton"
    # Move the question from Course 1 (course context) to Course 2's qbank activity (module context).
    And I am on the "Course 1" "core_question > course question bank" page
    And I apply question bank filter "Category" with value "Test questions"
    And I click on "RecordRTC-001" "checkbox"
    And I open the question bank bulk actions menu if present
    And I click on "move" "button"
    And I open the autocomplete suggestions list in the ".search-banks" "css_element"
    And I click on "C2 - Question bank 2" item in the autocomplete list
    And I open the autocomplete suggestions list in the ".search-categories" "css_element"
    And I click on "Target category" item in the autocomplete list
    And I click on "Move questions" "button"
    And I should see "Are you sure you want to move these questions?"
    And I click on "Confirm" "button"
    And I wait until the page is ready
    Then I should see "Questions successfully moved"
    # Verify image in the per-input feedback is still served correctly.
    And I am on the "Question bank 2" "core_question > question bank" page
    And I apply question bank filter "Category" with value "Target category"
    And I choose "Edit question" action for "RecordRTC-001" in the question bank
    And I expand all fieldsets
    And I switch to the "Feedback for 'development'" TinyMCE editor iframe
    Then "img[alt='Feedback image']" "css_element" should exist
