function figurePaths = runControlSurfaceExperiment()
%RUNCONTROLSURFACEEXPERIMENT Draw and check the output for all inputs.
%   FIGUREPATHS lists the figures: surface, contour plot and response curves.

% Make the project functions available when the session is not initialised.
if isempty(which("createPitchFIS"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

fis = createPitchFIS();
gridPointCount = 101;
% With outputs, GENSURF returns the values instead of drawing them. The error
% changes along the columns and the rate along the rows.
[speedError, errorRate, command] = gensurf(fis, gensurfOptions("NumGridPoints", gridPointCount));
data = struct("speedError", speedError, "errorRate", errorRate, "command", command);

figurePaths = [ ...
    saveExperimentOutput("fuzzy_control_surface", drawSurface(data), data), ...
    saveExperimentOutput("fuzzy_control_contour", drawContour(data), data), ...
    saveExperimentOutput("fuzzy_response_curves", drawResponseCurves(fis), data)];
printChecks(data);
printMethodChecks(fis, data);
fprintf("  Figure: %s\n", figurePaths);
end

function printChecks(data)
%PRINTCHECKS Report whether the surface behaves consistently.
command = data.command;
stepSize = data.speedError(1, 2) - data.speedError(1, 1);
isTooFastAndRising = data.speedError >= 0 & data.errorRate >= 0;
isTooSlowAndFalling = data.speedError <= 0 & data.errorRate <= 0;

fprintf("\nControl surface, %d by %d points\n", size(command));
fprintf("  Range of the output: %.4f to %.4f\n", min(command, [], "all"), max(command, [], "all"));
fprintf("  Undefined values: %d\n", nnz(~isfinite(command)));
fprintf("  Wrong direction: %d\n", nnz(isTooFastAndRising & command < -1e-9) + ...
    nnz(isTooSlowAndFalling & command > 1e-9));
fprintf("  Largest change for a step of %.2f: %.4f (error), %.4f (rate)\n", stepSize, ...
    max(abs(diff(command, 1, 2)), [], "all"), max(abs(diff(command, 1, 1)), [], "all"));

% The command should never get weaker when the error or its trend grows.
printLargestDrop("speed error", cummax(command, 2) - command);
printLargestDrop("error rate", cummax(command, 1) - command);

    function printLargestDrop(name, drop)
        [largest, index] = max(drop(:));
        if largest < 1e-9
            fprintf("  Growing %s: the output never falls\n", name);
        else
            fprintf("  Growing %s: the output falls by up to %.4f, at error %.2f and rate %.2f\n", ...
                name, largest, data.speedError(index), data.errorRate(index));
        end
    end
end

function printMethodChecks(fis, data)
%PRINTMETHODCHECKS Show what comes from the calculation and not from the rules.
%   EVALFIS describes the output shape with 101 points. The second check uses
%   the same rules, but multiplies and adds instead of taking the minimum and
%   the maximum. It explains the falling output and is not a new design.
points = 1:5:width(data.command);
inputs = [reshape(data.speedError(points, points), [], 1), ...
    reshape(data.errorRate(points, points), [], 1)];
exact = evalfis(fis, inputs, evalfisOptions("NumSamplePoints", 10001));
usual = reshape(data.command(points, points), [], 1);
fprintf("  101 instead of 10001 points for the output shape: up to %.4f difference\n", ...
    max(abs(exact - usual)));

config = fuzzyConfig();
config.inference.andMethod = "prod";
config.inference.implicationMethod = "prod";
config.inference.aggregationMethod = "sum";
other = reshape(evalfis(createPitchFIS(config), ...
    [data.speedError(:), data.errorRate(:)]), size(data.command));
fprintf("  Growing error rate with product and sum: the output falls by up to %.4f\n", ...
    max(cummax(other, 1) - other, [], "all"));
end

function figureHandle = drawSurface(data)
%DRAWSURFACE Three-dimensional view.
figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 540]);
axesHandle = axes(figureHandle);
applyPlotStyle(axesHandle);
surface = surf(axesHandle, data.speedError, data.errorRate, data.command, ...
    "EdgeColor", "none", "FaceColor", "interp");

% A coarse mesh shows the shape without covering the colours.
lines = 1:10:width(data.command);
plot3(axesHandle, data.speedError(:, lines), data.errorRate(:, lines), data.command(:, lines), ...
    "Color", [0.35 0.35 0.35], "LineWidth", 0.4);
plot3(axesHandle, data.speedError(lines, :).', data.errorRate(lines, :).', ...
    data.command(lines, :).', "Color", [0.35 0.35 0.35], "LineWidth", 0.4);

view(axesHandle, -37.5, 28);
zlim(axesHandle, [-0.6 1]);
applyCommandColours(axesHandle, surface);
xlabel(axesHandle, "Speed error (normalised)");
ylabel(axesHandle, "Error rate (normalised)");
zlabel(axesHandle, "Pitch-rate command (normalised)");
title(axesHandle, "Fuzzy control surface", "FontSize", 12, "Color", "black");
end

function figureHandle = drawContour(data)
%DRAWCONTOUR View from above, with the command of each rule at its place.
config = fuzzyConfig();
figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 720 560]);
axesHandle = axes(figureHandle);
applyPlotStyle(axesHandle);
% The levels lie between the tenths, so that the middle band means "about 0".
[lines, contours] = contourf(axesHandle, data.speedError, data.errorRate, data.command, ...
    -0.45:0.1:0.85, "LineColor", [0.45 0.45 0.45], "LineWidth", 0.5);
clabel(lines, contours, [-0.25 0.25 0.45 0.65], "FontSize", 8, "Color", [0.25 0.25 0.25]);
applyCommandColours(axesHandle, contours);

places = [-0.8 0 0.8];
for row = 1:3
    for column = 1:3
        label = regexprep(config.rules.commands(row, column), "([a-z])([A-Z])", "$1 $2");
        text(axesHandle, places(row), places(column), label, "FontSize", 9, ...
            "FontWeight", "bold", "HorizontalAlignment", "center", "Color", "black", ...
            "BackgroundColor", "white", "Margin", 2);
    end
end
axis(axesHandle, [-1 1 -1 1]);
xlabel(axesHandle, "Speed error (normalised): too slow \leftarrow 0 \rightarrow too fast");
ylabel(axesHandle, "Error rate (normalised): falling \leftarrow 0 \rightarrow rising");
title(axesHandle, "Pitch-rate command for all inputs, with the nine rules", ...
    "FontSize", 12, "Color", "black");
end

function figureHandle = drawResponseCurves(fis)
%DRAWRESPONSECURVES Cuts through the surface.
values = linspace(-1, 1, 401).';
colours = [0.145 0.490 0.878; 0.450 0.450 0.450; 0.957 0.447 0.188];
figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 860 400]);
layout = tiledlayout(figureHandle, 1, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Cuts through the control surface", "FontSize", 12, "FontWeight", "bold");

drawCuts(nexttile(layout), [0.8 0 -0.8], ["Rising", "Stable", "Falling"], ...
    @(fixed) [values, repmat(fixed, size(values))], "Speed error (normalised)", "Error rate");
drawCuts(nexttile(layout), [0.5 0 -0.5], ["+0.5", "0", "-0.5"], ...
    @(fixed) [repmat(fixed, size(values)), values], "Error rate (normalised)", "Speed error");

    function drawCuts(axesHandle, fixedValues, names, createInputs, axisText, legendTitle)
        applyPlotStyle(axesHandle);
        % The middle curve is dashed, because it partly covers another one.
        styles = ["-", "--", "-"];
        for index = 1:3
            curves(index) = plot(axesHandle, values, evalfis(fis, createInputs(fixedValues(index))), ...
                styles(index), "LineWidth", 1.75, "Color", colours(4 - index, :), ...
                "DisplayName", names(index)); %#ok<AGROW>
        end
        uistack(curves(2), "top");
        ylim(axesHandle, [-0.6 1]);
        xlabel(axesHandle, axisText);
        ylabel(axesHandle, "Pitch-rate command (normalised)");
        legendHandle = legend(axesHandle, curves, "Location", "northwest", "Box", "off");
        title(legendHandle, legendTitle, "FontWeight", "normal");
    end
end

function applyCommandColours(axesHandle, plotHandle)
%APPLYCOMMANDCOLOURS Blue for less pitch, grey for hold, orange for more.
blue = [0.145 0.490 0.878];
grey = [0.940 0.940 0.940];
orange = [0.957 0.447 0.188];
colours = interp1([0 0.5 1], [blue; grey; orange], linspace(0, 1, 256));
colormap(axesHandle, colours);
clim(axesHandle, [-0.85 0.85]);                             % zero is always grey
bar = colorbar(axesHandle);
bar.Limits = [-0.45 0.85];
bar.Label.String = compose("Pitch-rate command (1 = %.0f °/s)", fuzzyConfig().scaling.pitchRateScaleDeg);
bar.Label.FontSize = 9;
bar.Color = axesHandle.XColor;
set(plotHandle, "HandleVisibility", "off");
end
