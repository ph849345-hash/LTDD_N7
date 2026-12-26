package vn.smartcook.profile;

import java.time.LocalDateTime;

public class RenameCooldownException extends RuntimeException {
    private static final long serialVersionUID = 1L;
    private final LocalDateTime nextRenameAllowedAt;

    public RenameCooldownException(String message, LocalDateTime nextRenameAllowedAt) {
        super(message);
        this.nextRenameAllowedAt = nextRenameAllowedAt;
    }

    public LocalDateTime getNextRenameAllowedAt() {
        return nextRenameAllowedAt;
    }
}
