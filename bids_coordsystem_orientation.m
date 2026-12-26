% BIDS_COORDSYSTEM_ORIENTATION - EEG axes for a BIDS coordinate system.
%   orientation = bids_coordsystem_orientation(EEG.chaninfo.BIDS, spaceLabel)
% Returns 'RAS' (right, anterior, superior), 'ALS' (EEGLAB), or '' if unknown.
% Prefer the matching space (default unlabelled), otherwise the first system.

function orientation = bids_coordsystem_orientation(coordsystem, spaceLabel)
    orientation = '';
    if nargin < 2, spaceLabel = ''; end
    if isempty(coordsystem), return; end
    if isfield(coordsystem, 'coordsystems')
        systems = coordsystem.coordsystems;
        if isempty(systems), return; end
        coordsystem = systems{1};
        for i = 1:numel(systems)
            if isfield(systems{i}, 'space') && strcmp(systems{i}.space, spaceLabel)
                coordsystem = systems{i};
                break;
            end
        end
    end

    % Match EEGPrep's EEG_BIDS/coords.py and the BIDS coordinate systems appendix.
    if isfield(coordsystem, 'EEGCoordinateSystemDescription') && strcmp(coordsystem.EEGCoordinateSystemDescription, 'EEGLAB')
        orientation = 'ALS';
        return;
    end
    if ~isfield(coordsystem, 'EEGCoordinateSystem'), return; end
    name = coordsystem.EEGCoordinateSystem;
    if ~ischar(name) && ~isStringScalar(name), return; end
    name = strtrim(name);
    als = {'EEGLAB', 'EEGLAB-HJ', 'CTF', '4DBti', 'KitYokogawa'};
    ras = {'CapTrak', 'NeuromagElektaMEGIN', 'ElektaNeuromag', 'ChietiItab', ...
        'ICBM452AirSpace', 'ICBM452Warp5Space', 'IXI549Space', 'fsaverage', ...
        'fsaverageSym', 'fsLR', 'MNIColin27', 'MNI152Lin', 'MNI152NLin6Sym', ...
        'MNI152NLin6Asym', 'MNI305', 'NIHPD', 'OASIS30AntsOASISAnts', ...
        'OASIS30Atropos', 'Talairach', 'UNCInfant', 'fsaverage3', 'fsaverage4', ...
        'fsaverage5', 'fsaverage6', 'MNI152NLin2009aSym', 'MNI152NLin2009aAsym', ...
        'MNI152NLin2009bSym', 'MNI152NLin2009bAsym', 'MNI152NLin2009cSym', ...
        'MNI152NLin2009cAsym', 'UNCInfant0V21', 'UNCInfant0V22', 'UNCInfant0V23', ...
        'UNCInfant1V21', 'UNCInfant1V22', 'UNCInfant1V23', ...
        'UNCInfant2V21', 'UNCInfant2V22', 'UNCInfant2V23'};
    if contains(upper(name), 'EEGLAB') || any(strcmpi(name, als))
        orientation = 'ALS';
    elseif any(strcmpi(name, ras))
        orientation = 'RAS';
    end
end
