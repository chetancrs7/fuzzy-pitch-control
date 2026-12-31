function figurePaths = runMembershipFunctionPlots()
%RUNMEMBERSHIPFUNCTIONPLOTS Draw the membership functions of every variable.
%   FIGUREPATHS lists the three saved figures. Needs Fuzzy Logic Toolbox.

% Make the project functions available when the session is not initialised.
if isempty(which("createPitchFIS"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

config = fuzzyConfig();
fis = createPitchFIS(config);
scaling = config.scaling;

figurePaths = [ ...
    drawVariable(fis, "input", 1, "speed_error_membership_functions", ...
        "Speed error membership functions", ...
        compose("Normalised speed error (1 = %.2f rpm above rated speed)", ...
            scaling.maxSpeedError * 60 / (2 * pi))), ...
    drawVariable(fis, "input", 2, "error_rate_membership_functions", ...
        "Error rate membership functions", ...
        compose("Normalised error rate (1 = speed error rising by %.2f rpm per second)", ...
            scaling.maxSpeedErrorRate * 60 / (2 * pi))), ...
    drawVariable(fis, "output", 1, "pitch_rate_membership_functions", ...
        "Pitch-rate command membership functions", ...
        compose("Normalised pitch-rate command (1 = %.0f °/s towards feather)", ...
            scaling.pitchRateScaleDeg))];

fprintf("\nMembership functions\n");
fprintf("  Figure: %s\n", figurePaths);
end

function figurePath = drawVariable(fis, group, position, fileName, titleText, axisText)
%DRAWVARIABLE Draw and save the membership functions of one variable.
if group == "input"
    functions = fis.Inputs(position).MembershipFunctions;
else
    functions = fis.Outputs(position).MembershipFunctions;
end
names = [functions.Name];
colours = chooseColours(numel(names));

% With outputs, PLOTMF returns the points instead of drawing them. Drawing
% them here gives the figures the same style as all others in the project.
[values, degrees] = plotmf(fis, char(group), position, 2001);

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 360]);
axesHandle = axes(figureHandle);
applyPlotStyle(axesHandle);
for index = 1:numel(names)
    % Leave out the long parts at zero, where all lines would overlap.
    isShown = conv(degrees(:, index) > 0, [1 1 1], "same") > 0;
    plot(axesHandle, values(isShown, index), degrees(isShown, index), ...
        "LineWidth", 1.75, "Color", colours(index, :));
    writeName(axesHandle, names(index), index, numel(names), ...
        values(degrees(:, index) > 1 - 1e-9, index));
end
xlim(axesHandle, [-1 1]);
ylim(axesHandle, [0 1.15]);
xticks(axesHandle, -1:0.2:1);
yticks(axesHandle, 0:0.25:1);
xlabel(axesHandle, axisText);
ylabel(axesHandle, "Degree of membership");
title(axesHandle, titleText, "FontSize", 12, "Color", "black");

data.values = values;
data.degrees = degrees;
data.names = names;
figurePath = saveExperimentOutput(fileName, figureHandle, data);
end

function writeName(axesHandle, name, index, count, fullyTrue)
%WRITENAME Write a name above the part where its function is fully true.
%   The outer names start at the edges, so that they stay inside the axes.
if index == 1
    position = -0.985;
    alignment = "left";
elseif index == count
    position = 0.985;
    alignment = "right";
else
    position = mean(fullyTrue);
    alignment = "center";
end
label = regexprep(name, "([a-z])([A-Z])", "$1 $2");         % DecreaseFast -> Decrease Fast
text(axesHandle, position, 1.03, label, "HorizontalAlignment", alignment, ...
    "VerticalAlignment", "bottom", "FontSize", 9, "Color", [0.25 0.25 0.25]);
end

function colours = chooseColours(count)
%CHOOSECOLOURS Blue for the lower side, grey for the middle, orange for the
%   upper side. The strongest functions of the output are darker.
colours = [ ...
    0.050 0.260 0.550
    0.145 0.490 0.878
    0.450 0.450 0.450
    0.957 0.447 0.188
    0.680 0.240 0.030];
if count == 3
    colours = colours(2:4, :);
end
end
