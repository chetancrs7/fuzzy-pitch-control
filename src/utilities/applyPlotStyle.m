function applyPlotStyle(axesHandle)
%APPLYPLOTSTYLE Give an axes object the common look of the project figures.
%   APPLYPLOTSTYLE(AXESHANDLE) sets a light background, thin grid lines and
%   three line colours that stay distinct with common colour vision
%   deficiencies. Call it before plotting, because it keeps later lines.

arguments
    axesHandle (1,1) matlab.graphics.axis.Axes
end

lineColours = [ ...
    0.145 0.490 0.878    % blue
    0.957 0.447 0.188    % orange
    0.000 0.722 0.580];  % green-blue

set(axesHandle, "ColorOrder", lineColours, "NextPlot", "add", "Box", "off", ...
    "Color", "white", "XColor", [0.4 0.4 0.4], "YColor", [0.4 0.4 0.4], ...
    "GridColor", [0.75 0.75 0.75], "FontSize", 9);
grid(axesHandle, "on");
end
