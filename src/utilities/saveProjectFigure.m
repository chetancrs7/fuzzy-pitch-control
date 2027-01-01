function figurePath = saveProjectFigure(name, figureHandle)
%SAVEPROJECTFIGURE Write a figure to results/figures/NAME.png and return its path.
%   A figure with the same name is replaced. Figures can always be drawn again
%   from the stored data.

arguments
    name (1,1) string
    figureHandle (1,1) matlab.ui.Figure
end

projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
figurePath = fullfile(string(projectRoot), "results", "figures", name + ".png");
exportgraphics(figureHandle, figurePath, "Resolution", 150);
end
