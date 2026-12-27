package {{BASE_PACKAGE}}.common.domain.validation.rules;

import {{BASE_PACKAGE}}.common.domain.validation.ValidationRule;

import java.util.List;

public class DummyRule implements ValidationRule<String> {

    @Override
    public void validate(String string, List<String> errors) {
        if (string == null || string.trim().isEmpty()) {
            errors.add("String cannot be null or empty");
        }
    }
}
