function sweptArea = calculateSweptArea(rotorRadius)
%CALCULATESWEPTAREA Area of the circle that the blades sweep.
%   SWEPTAREA = CALCULATESWEPTAREA(ROTORRADIUS) returns pi*R^2 in m^2 for a
%   rotor radius in m, measured perpendicular to the rotor axis.

arguments
    rotorRadius (1,1) double {mustBeFinite, mustBePositive}
end

sweptArea = pi * rotorRadius^2;
end
