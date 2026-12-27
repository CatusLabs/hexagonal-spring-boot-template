package {{BASE_PACKAGE}}.common.domain.validation;

import {{BASE_PACKAGE}}.common.domain.validation.rules.DummyRule;
import org.jspecify.annotations.NonNull;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class ValidatorTest {

    @Test
    @DisplayName("Given an dummy validator with one rule, when validated, then it should do validation")
    void givenItemValidatorWithOneRule_whenValidated_thenDoValidation() {
        // GIVEN
        var foo = "";
        var varlidator = new Validator<String>().addRule(new DummyRule());

        // WHEN
        var outcome = varlidator.validate(foo);

        // THEN
        assertThat(outcome)
                .isInstanceOf(Outcome.Failure.class)
                .extracting(failure -> ((Outcome.Failure<String>) failure).message())
                .isEqualTo("String cannot be null or empty");
    }

    @Test
    @DisplayName("Given an validator with no validation rules, when validation is called, then throw exception")
    void givenValidatorWithNoRule_whenValidationCalled_thenThrowException() {
        //GIVEN
        var foo = "some text";
        var validator = new Validator<>();

        //WHEN & THEN
        assertThatThrownBy(() -> validator.validate(foo))
                .isInstanceOf(IllegalStateException.class)
                .hasMessage("No validation rules have been added");
    }

    @Test
    @DisplayName("Given an validator with null as rule, when validation is called, then throw exception")
    void givenValidatorWithNullRule_whenValidationCalled_thenThrowException() {
        // GIVEN
        var validator = new Validator<>();

        // WHEN & THEN
        assertThatThrownBy(() -> validator.addRule(null))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessage("Validation rule cannot be null");
    }

    @Test
    @DisplayName("Given a valid item and one rule, when validated, then return Success with the item")
    void givenValidItemAndOneRule_whenValidated_thenReturnSuccess() {
        // GIVEN
        var validString = "hello";
        var validator = new Validator<String>().addRule(new DummyRule());

        // WHEN
        var outcome = validator.validate(validString);

        // THEN
        assertThat(outcome)
                .isInstanceOf(Outcome.Success.class);
        assertThat(((Outcome.Success<String>) outcome).value())
                .isEqualTo("hello");
    }

    @Test
    @DisplayName("Given a valid item and multiple rules, when all pass, then return Success with the item")
    void givenValidItemAndMultipleRules_whenAllPass_thenReturnSuccess() {
        // GIVEN
        var validString = "hello world";
        var validator = new Validator<String>()
                .addRule(new DummyRule())
                .addRule(stringThreeCharsRule());

        // WHEN
        var outcome = validator.validate(validString);

        // THEN
        assertThat(outcome)
                .isInstanceOf(Outcome.Success.class);
        assertThat(((Outcome.Success<String>) outcome).value())
                .isEqualTo("hello world");
    }

    private static @NonNull ValidationRule<String> stringThreeCharsRule() {
        return (item, errors) -> {
            if (item.length() < 3) {
                errors.add("String must be at least 3 characters");
            }
        };
    }

    @Test
    @DisplayName("Given a valid item, when validated, then Success toOptional returns the item")
    void givenValidItem_whenValidated_thenSuccessToOptionalReturnsItem() {
        // GIVEN
        var validString = "present";
        var validator = new Validator<String>().addRule(new DummyRule());

        // WHEN
        var outcome = validator.validate(validString);

        // THEN
        assertThat(outcome.toOptional())
                .isPresent()
                .contains("present");
    }

}