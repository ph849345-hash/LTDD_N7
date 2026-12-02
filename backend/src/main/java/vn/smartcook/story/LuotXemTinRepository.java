package vn.smartcook.story;

import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LuotXemTinRepository extends JpaRepository<LuotXemTin, LuotXemTin.StoryViewId> {
    boolean existsByIdStoryIdAndIdViewerId(UUID storyId, UUID viewerId);
    long countByIdStoryId(UUID storyId);
}
