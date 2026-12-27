---
inclusion: auto
---

# Outcome and Validation

`Outcome<T>` lives in `common-domain` (`{{BASE_PACKAGE}}.common.domain.validation`). It is a sealed interface with two records: `Success<T>(T value)` and `Failure<T>(String message)`. Use it for expected, recoverable failures such as validation. Do not use it for programming errors or infrastructure faults, which stay exceptions.

Source: `common-domain/src/main/java/{{BASE_PACKAGE_PATH}}/common/domain/validation/Outcome.java`. Tests: `OutcomeTest` in the same package under `src/test`.

## Rules

- A `Success` value must not be null. The constructor throws `IllegalArgumentException`.
- The failure type is a `String` message. There is no typed error.
- Create outcomes with `Outcome.success(v)` and `Outcome.failure(msg)`. Use `Outcome.fromOptional(optional, msg)` to convert an `Optional`.
- `Outcome` is pure Java, so it is safe in `domain` and `usecase`.
- Convert to an exception or response at the edge. Domain code returns the `Outcome` and adapters decide what to do with it.

## Validation

Entities implement `Validatable` and build a `Validator<T>` from `ValidationRule<T>` implementations. `Validator` runs every rule, collects all errors, and joins them with `", "` into one `Failure`. A validator with no rules throws `IllegalStateException`.

```java
public Outcome<Document> validate() {
    return new Validator<Document>()
        .addRule(new DocumentTitleRule())
        .addRule(new DocumentMimeTypeRule())
        .validate(this);
}

public class DocumentTitleRule implements ValidationRule<Document> {
    @Override
    public void validate(Document doc, List<String> errors) {
        if (doc.getTitle() == null || doc.getTitle().isBlank()) {
            errors.add("Title cannot be empty");
        }
    }
}
```

## Operations

| Goal | Method |
|---|---|
| Transform the value | `map(fn)` |
| Chain a step that can fail | `flatMap(fn)` |
| Get the value or throw | `getOrElseThrow(msg -> new XException(msg))` |
| Get the value or a default | `getOrElse(default)`, `getOrElseGet(msg -> ...)` |
| Handle both cases | `fold(onFailure, onSuccess)` |
| Side effect on success or failure | `peek(consumer)`, `peekFailure(consumer)` |
| Recover from a failure | `recover(msg -> value)`, `recoverWith(msg -> outcome)` |
| Add context to the message | `mapFailure(msg -> "Upload failed: " + msg)` |
| Interop | `toOptional()`, `stream()`, `isSuccess()`, `isFailure()` |
| Combine outcomes | `Outcome.merge(value, o1, o2, ...)` joins all failure messages |

## Examples

```java
// Use case: validate, publish an event, throw on failure
Document doc = document.validate()
    .peek(d -> publisher.publish(new DocumentUploadedEvent(d.getId())))
    .getOrElseThrow(DocumentValidationException::new);

// Chain steps that can fail
Outcome<Document> result = parseInput(raw)
    .flatMap(input -> repository.findById(input.id()));

// Controller: map to an HTTP response
return outcome.fold(
    error -> ResponseEntity.badRequest().body(error),
    ResponseEntity::ok);

// Keep only valid items from a list
List<Document> valid = documents.stream()
    .map(Document::validate)
    .flatMap(Outcome::stream)
    .toList();
```

## Testing

Assert on the type and content with AssertJ, following `testing.md`:

```java
assertThat(result).isInstanceOf(Outcome.Success.class);
assertThat(((Outcome.Failure<Document>) result).message()).contains("Title");
```
