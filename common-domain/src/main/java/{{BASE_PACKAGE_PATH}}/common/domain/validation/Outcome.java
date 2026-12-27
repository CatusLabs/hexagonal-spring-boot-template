package {{BASE_PACKAGE}}.common.domain.validation;

import java.util.Arrays;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.function.Consumer;
import java.util.function.Function;
import java.util.function.Supplier;
import java.util.stream.Stream;

/**
 * A monadic result type representing either a successful value ({@link Success})
 * or a failure with an error message ({@link Failure}).
 *
 * <p>{@code Outcome} is a sealed interface that enforces exhaustive handling of both
 * cases at compile time. It provides monadic composition via {@link #map} and {@link #flatMap},
 * side-effect chaining via {@link #peek}, and multiple terminal operations for escaping
 * the monadic context.
 *
 * <p>Typical usage with domain validation:
 * <pre>{@code
 * Document doc = document.validate()
 *     .getOrElseThrow(DocumentValidationException::new);
 * }</pre>
 *
 * <p>Chaining multiple operations:
 * <pre>{@code
 * Outcome<Report> result = document.validate()
 *     .map(Report::fromDocument)
 *     .peek(report -> publisher.publish(new ReportCreatedEvent(report.getId())));
 * }</pre>
 *
 * @param <T> the type of the success value
 */
public sealed interface Outcome<T> permits Outcome.Success, Outcome.Failure {

    // --- Core monadic operations ---

    /**
     * Transform the success value using the given function.
     * If this is a {@link Failure}, the mapper is not invoked and the failure propagates unchanged.
     *
     * @param mapper function to apply to the success value
     * @param <R> the type of the transformed value
     * @return a new {@code Outcome} with the mapped value, or the original failure
     */
    <R> Outcome<R> map(Function<T, R> mapper);

    /**
     * Transform the success value into a new {@code Outcome} using the given function.
     * Enables sequencing of operations that may themselves fail.
     *
     * <pre>{@code
     * Outcome<Document> result = parseInput(raw)
     *     .flatMap(input -> repository.findById(input.id()));
     * }</pre>
     *
     * @param mapper function producing a new {@code Outcome} from the success value
     * @param <R> the type of the resulting success value
     * @return the {@code Outcome} produced by the mapper, or the original failure
     */
    <R> Outcome<R> flatMap(Function<T, Outcome<R>> mapper);

    // --- Terminal operations (escaping the monad) ---

    /**
     * Extract the success value or throw an exception produced by the mapper.
     *
     * <pre>{@code
     * Document doc = document.validate()
     *     .getOrElseThrow(DocumentValidationException::new);
     * }</pre>
     *
     * @param exceptionMapper function that creates a throwable from the failure message
     * @param <X> the exception type
     * @return the success value
     * @throws X if this is a {@link Failure}
     */
    <X extends Throwable> T getOrElseThrow(Function<String, X> exceptionMapper) throws X;

    /**
     * Extract the success value or return the provided default.
     *
     * @param defaultValue value to return if this is a failure
     * @return the success value or the default
     */
    T getOrElse(T defaultValue);

    /**
     * Extract the success value or compute a fallback from the error message.
     *
     * @param supplier function that produces a fallback value from the failure message
     * @return the success value or the computed fallback
     */
    T getOrElseGet(Function<String, T> supplier);

    /**
     * Exhaustive fold — transform both branches into a single result type.
     * Guarantees both cases are handled.
     *
     * <pre>{@code
     * ResponseEntity<?> response = outcome.fold(
     *     error -> ResponseEntity.badRequest().body(error),
     *     doc -> ResponseEntity.ok(doc)
     * );
     * }</pre>
     *
     * @param onFailure function applied to the error message if this is a failure
     * @param onSuccess function applied to the value if this is a success
     * @param <R> the common return type
     * @return the result of applying the appropriate function
     */
    <R> R fold(Function<String, R> onFailure, Function<T, R> onSuccess);

    // --- Side-effect operations (staying in the monad) ---

    /**
     * Perform a side effect on the success value without altering the outcome.
     * The action is not invoked if this is a failure.
     *
     * <pre>{@code
     * document.validate()
     *     .peek(doc -> eventPublisher.publish(new DocumentUploadedEvent(doc.getId())))
     *     .getOrElseThrow(ValidationException::new);
     * }</pre>
     *
     * @param action consumer to invoke on the success value
     * @return this outcome, unchanged
     */
    Outcome<T> peek(Consumer<T> action);

    /**
     * Perform a side effect on the failure message without altering the outcome.
     * The action is not invoked if this is a success.
     *
     * @param action consumer to invoke on the error message
     * @return this outcome, unchanged
     */
    Outcome<T> peekFailure(Consumer<String> action);

    // --- Recovery ---

    /**
     * Convert a failure into a success using a recovery function.
     * If this is already a success, the recovery is not invoked.
     *
     * @param recovery function that produces a value from the error message
     * @return a success outcome (either the original or the recovered one)
     */
    Outcome<T> recover(Function<String, T> recovery);

    /**
     * Attempt recovery with a function that may itself produce a new failure.
     *
     * @param recovery function that produces a new {@code Outcome} from the error message
     * @return the recovered outcome, or the original success
     */
    Outcome<T> recoverWith(Function<String, Outcome<T>> recovery);

    /**
     * Transform the error message without affecting the success path.
     * Useful for adding context or translating error messages.
     *
     * <pre>{@code
     * Outcome<Document> result = document.validate()
     *     .mapFailure(msg -> "Upload failed: " + msg);
     * }</pre>
     *
     * @param mapper function to transform the error message
     * @return a new failure with the transformed message, or the original success
     */
    Outcome<T> mapFailure(Function<String, String> mapper);

    // --- Interop ---

    /**
     * Convert to an {@link Optional}: present for success, empty for failure.
     *
     * @return the success value wrapped in an optional, or empty
     */
    Optional<T> toOptional();

    /**
     * Convert to a {@link Stream}: single-element for success, empty for failure.
     * Useful for integrating with stream pipelines.
     *
     * <pre>{@code
     * List<Document> valid = documents.stream()
     *     .map(Document::validate)
     *     .flatMap(Outcome::stream)
     *     .toList();
     * }</pre>
     *
     * @return a stream containing the success value, or an empty stream
     */
    Stream<T> stream();

    // --- Query ---

    /**
     * @return {@code true} if this is a {@link Success}
     */
    boolean isSuccess();

    /**
     * @return {@code true} if this is a {@link Failure}
     */
    boolean isFailure();

    // --- Static factories ---

    /**
     * Create a successful outcome wrapping the given value.
     *
     * @param value the success value (must not be null)
     * @param <T> the value type
     * @return a {@link Success} outcome
     */
    static <T> Outcome<T> success(T value) {
        return new Success<>(value);
    }

    /**
     * Create a failed outcome with the given error message.
     *
     * @param message the error description
     * @param <T> the expected success type
     * @return a {@link Failure} outcome
     */
    static <T> Outcome<T> failure(String message) {
        return new Failure<>(message);
    }

    /**
     * Bridge from {@link Optional} to {@code Outcome}.
     *
     * @param optional the optional to convert
     * @param errorMessage the error message to use if the optional is empty
     * @param <T> the value type
     * @return a success if present, failure with the message otherwise
     */
    static <T> Outcome<T> fromOptional(Optional<T> optional, String errorMessage) {
        return optional
                .map(Outcome::success)
                .orElseGet(() -> failure(errorMessage));
    }

    /**
     * Bridge from {@link Optional} to {@code Outcome} with a lazy error message.
     *
     * @param optional the optional to convert
     * @param errorMessageSupplier supplier for the error message (invoked only on empty)
     * @param <T> the value type
     * @return a success if present, failure with the supplied message otherwise
     */
    static <T> Outcome<T> fromOptional(Optional<T> optional, Supplier<String> errorMessageSupplier) {
        return optional
                .map(Outcome::success)
                .orElseGet(() -> failure(errorMessageSupplier.get()));
    }

    /**
     * Merge multiple outcomes into one. If all are successful, returns a success
     * wrapping the provided value. If any are failures, returns a failure with
     * all error messages joined by commas.
     *
     * @param value the value to wrap on success
     * @param outcomes the outcomes to check
     * @param <T> the value type
     * @return a merged outcome
     */
    static <T> Outcome<T> merge(T value, Outcome<?>... outcomes) {
        List<String> errors = Arrays.stream(outcomes)
                .filter(o -> o instanceof Failure)
                .map(o -> ((Failure<?>) o).message())
                .toList();

        if (errors.isEmpty()) {
            return new Success<>(value);
        } else {
            return new Failure<>(String.join(", ", errors));
        }
    }

    // --- Success record ---

    record Success<T>(T value) implements Outcome<T> {
        public Success {
            if (Objects.isNull(value)) {
                throw new IllegalArgumentException("Success value cannot be null");
            }
        }

        @Override
        public <R> Outcome<R> map(Function<T, R> mapper) {
            return new Success<>(mapper.apply(value));
        }

        @Override
        public <R> Outcome<R> flatMap(Function<T, Outcome<R>> mapper) {
            return mapper.apply(value);
        }

        @Override
        public <X extends Throwable> T getOrElseThrow(Function<String, X> exceptionMapper) {
            return value;
        }

        @Override
        public T getOrElse(T defaultValue) {
            return value;
        }

        @Override
        public T getOrElseGet(Function<String, T> supplier) {
            return value;
        }

        @Override
        public <R> R fold(Function<String, R> onFailure, Function<T, R> onSuccess) {
            return onSuccess.apply(value);
        }

        @Override
        public Outcome<T> peek(Consumer<T> action) {
            action.accept(value);
            return this;
        }

        @Override
        public Outcome<T> peekFailure(Consumer<String> action) {
            return this;
        }

        @Override
        public Outcome<T> recover(Function<String, T> recovery) {
            return this;
        }

        @Override
        public Outcome<T> recoverWith(Function<String, Outcome<T>> recovery) {
            return this;
        }

        @Override
        public Outcome<T> mapFailure(Function<String, String> mapper) {
            return this;
        }

        @Override
        public Optional<T> toOptional() {
            return Optional.of(value);
        }

        @Override
        public Stream<T> stream() {
            return Stream.of(value);
        }

        @Override
        public boolean isSuccess() {
            return true;
        }

        @Override
        public boolean isFailure() {
            return false;
        }
    }

    // --- Failure record ---

    record Failure<T>(String message) implements Outcome<T> {

        @Override
        public <R> Outcome<R> map(Function<T, R> mapper) {
            return new Failure<>(message);
        }

        @Override
        public <R> Outcome<R> flatMap(Function<T, Outcome<R>> mapper) {
            return new Failure<>(message);
        }

        @Override
        public <X extends Throwable> T getOrElseThrow(Function<String, X> exceptionMapper) throws X {
            throw exceptionMapper.apply(message);
        }

        @Override
        public T getOrElse(T defaultValue) {
            return defaultValue;
        }

        @Override
        public T getOrElseGet(Function<String, T> supplier) {
            return supplier.apply(message);
        }

        @Override
        public <R> R fold(Function<String, R> onFailure, Function<T, R> onSuccess) {
            return onFailure.apply(message);
        }

        @Override
        public Outcome<T> peek(Consumer<T> action) {
            return this;
        }

        @Override
        public Outcome<T> peekFailure(Consumer<String> action) {
            action.accept(message);
            return this;
        }

        @Override
        public Outcome<T> recover(Function<String, T> recovery) {
            return new Success<>(recovery.apply(message));
        }

        @Override
        public Outcome<T> recoverWith(Function<String, Outcome<T>> recovery) {
            return recovery.apply(message);
        }

        @Override
        public Outcome<T> mapFailure(Function<String, String> mapper) {
            return new Failure<>(mapper.apply(message));
        }

        @Override
        public Optional<T> toOptional() {
            return Optional.empty();
        }

        @Override
        public Stream<T> stream() {
            return Stream.empty();
        }

        @Override
        public boolean isSuccess() {
            return false;
        }

        @Override
        public boolean isFailure() {
            return true;
        }
    }
}
