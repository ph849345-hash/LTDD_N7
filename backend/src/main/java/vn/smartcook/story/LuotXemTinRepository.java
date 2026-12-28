package vn.smartcook.story;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface LuotXemTinRepository extends JpaRepository<LuotXemTin, LuotXemTin.StoryViewId> {
    boolean existsByIdStoryIdAndIdViewerId(UUID storyId, UUID viewerId);
    long countByIdStoryId(UUID storyId);

    @Query("SELECT v.id.storyId FROM LuotXemTin v WHERE v.id.viewerId = :viewerId AND v.id.storyId IN :storyIds")
    List<UUID> findViewedStoryIdsByViewer(@Param("viewerId") UUID viewerId, @Param("storyIds") Collection<UUID> storyIds);

    @Query("SELECT v.id.storyId, COUNT(v) FROM LuotXemTin v WHERE v.id.storyId IN :storyIds GROUP BY v.id.storyId")
    List<Object[]> countViewsGroupedByStoryIds(@Param("storyIds") Collection<UUID> storyIds);
}
