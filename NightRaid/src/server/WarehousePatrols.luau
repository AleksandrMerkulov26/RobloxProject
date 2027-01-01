--!strict
-- Use the authored navigation points in MapConfigs, before heatmap adjustments.
return function(points: {Vector3}): {{Vector3}}
    assert(#points >= 13, "Warehouse patrol anchors missing")
    return {
        -- Upstairs, between the west office and the east stair.
        {points[4], points[5], points[6], points[7], points[8], points[7], points[6], points[5]},
        -- Ground floor, vault approach and return through the central aisle.
        {points[10], points[11], points[12], points[13]},
    }
end
