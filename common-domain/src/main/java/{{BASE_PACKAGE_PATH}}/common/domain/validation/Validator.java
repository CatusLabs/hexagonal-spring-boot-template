package {{BASE_PACKAGE}}.common.domain.validation;

import java.util.ArrayList;
import java.util.List;
import java.util.Objects;

/**
 * A composable validator that applies a chain of {@link ValidationRule}s to an item
 * and produces an {@link Outcome} representing either a validated value or accumulated errors.
 *
 * <p>Rules are added fluently via {@link #addRule} and executed in order. All rules are
 * always evaluated (errors are accumulated, not short-circuited), and the resulting
 * error messages are joined into a single comma-separated string on failure.
 *
 * <p>Usage:
 * <pre>{@code
 * Outcome<Document> result = new Validator<Document>()
 *     .addRule(new DocumentTitleRule())
 *     .addRule(new DocumentFilenameRule())
 *     .addRule(new DocumentMimeTypeRule())
 *     .validate(document);
 * }</pre>
 *
 * <p>Typically invoked from a domain entity's {@code validate()} method:
 * <pre>{@code
 * public Outcome<Document> validate() {
 *     return new Validator<Document>()
 *         .addRule(new DocumentTitleRule())
 *         .validate(this);
 * }
 * }</pre>
 *
 * @param <T> the type of object being validated
 * @see ValidationRule
 * @see Outcome
 */
public class Validator<T> {
    private final List<ValidationRule<T>> rules = new ArrayList<>();

    /**
     * Add a validation rule to the chain. Rules are evaluated in the order they are added.
     *
     * @param rule the rule to add (must not be null)
     * @return this validator for fluent chaining
     * @throws IllegalArgumentException if rule is null
     */
    public Validator<T> addRule(ValidationRule<T> rule) {
        if (Objects.isNull(rule)) {
            throw new IllegalArgumentException("Validation rule cannot be null");
        }

        rules.add(rule);
        return this;
    }

    /**
     * Validate the given item against all registered rules.
     *
     * <p>All rules are evaluated regardless of prior failures (error accumulation).
     * Returns {@link Outcome.Success} with the original item if no errors are found,
     * or {@link Outcome.Failure} with all error messages joined by commas.
     *
     * @param item the object to validate
     * @return an outcome containing the validated item or accumulated error messages
     * @throws IllegalStateException if no rules have been added
     */
    public Outcome<T> validate(T item) {
        if (rules.isEmpty()) {
            throw new IllegalStateException("No validation rules have been added");
        }

        List<String> errors = rules.stream()
                .flatMap(rule -> {
                    List<String> ruleErrors = new ArrayList<>();
                    rule.validate(item, ruleErrors);
                    return ruleErrors.stream();
                })
                .toList();

        if (errors.isEmpty()) {
            return new Outcome.Success<>(item);
        } else {
            return new Outcome.Failure<>(String.join(", ", errors));
        }
    }
}
