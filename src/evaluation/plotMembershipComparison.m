function figureHandle = plotMembershipComparison(original, tuned)
%PLOTMEMBERSHIPCOMPARISON Membership functions of two configurations.
%   FIGUREHANDLE = PLOTMEMBERSHIPCOMPARISON(ORIGINAL, TUNED) draws both inputs and
%   the output of two structures in the format of fuzzyConfig. The horizontal axes
%   show physical values, so the effect of the scaling constants is visible too.
%   Grey dashed lines belong to ORIGINAL and blue lines to TUNED.

arguments
    original (1,1) struct
    tuned (1,1) struct
end

rpmPerRadian = 60 / (2 * pi);
panels = { ...
    "speedError", "maxSpeedError", rpmPerRadian, "Speed error", "Speed error (rpm)"
    "errorRate", "maxSpeedErrorRate", rpmPerRadian, "Error rate", "Error rate (rpm/s)"
    "pitchRateCommand", "pitchRateScaleDeg", 1, "Pitch-rate command", "Pitch-rate command (°/s)"};

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 900 760]);
layout = tiledlayout(figureHandle, 3, 1, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Membership functions before and after the tuning", ...
    "FontSize", 12, "FontWeight", "bold");
ylabel(layout, "Degree of membership", "FontSize", 10);
for panel = 1:height(panels)
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    scales = [original.scaling.(panels{panel, 2}), tuned.scaling.(panels{panel, 2})] * panels{panel, 3};
    % An input beyond its scale counts as the end of the range, so the outer functions
    % stay true there. The output never leaves its range.
    if panels{panel, 1} == "pitchRateCommand"
        outerEnds = scales;
    else
        outerEnds = max(scales) * [1 1];
    end
    firstLine = drawFunctions(axesHandle, original.variables.(panels{panel, 1}), scales(1), outerEnds(1), ...
        {"--", "Color", [0.55 0.55 0.55], "LineWidth", 1.5});
    secondLine = drawFunctions(axesHandle, tuned.variables.(panels{panel, 1}), scales(2), outerEnds(2), ...
        {"-", "Color", axesHandle.ColorOrder(1, :), "LineWidth", 1.75});
    title(axesHandle, panels{panel, 4}, "FontSize", 10, "FontWeight", "normal");
    xlabel(axesHandle, panels{panel, 5});
    xlim(axesHandle, max(scales) * [-1 1]);
    ylim(axesHandle, [0 1.05]);
    if panel == 1
        legendHandle = legend(axesHandle, [firstLine, secondLine], ["Original", "Tuned"], ...
            "Orientation", "horizontal", "Box", "off");
        legendHandle.Layout.Tile = "north";
    end
end
end

function lineHandle = drawFunctions(axesHandle, variable, scale, outerEnd, style)
%DRAWFUNCTIONS Draw every function through its corners, the outer ones up to OUTEREND.
for membershipFunction = variable.membershipFunctions
    corners = membershipFunction.parameters;
    if membershipFunction.type == "trimf"
        heights = [0 1 0];
    else
        heights = [0 1 1 0];
    end
    isOuterEnd = abs(corners) == 1;
    heights(isOuterEnd) = 1;
    positions = corners * scale;
    positions(isOuterEnd) = corners(isOuterEnd) * outerEnd;
    lineHandle = plot(axesHandle, positions, heights, style{:});
end
end
