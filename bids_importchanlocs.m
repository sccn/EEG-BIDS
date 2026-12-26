% bids_importchanlocs - import channel info from channels.tsv and electrodes.tsv
% Usage:
%    [EEG, channelData, elecData] = bids_importchanlocs(EEG, channelFile, elecFile, coordFiles)
%
% Inputs:
%  'EEG'         - [struct] the EEG structure
%
%  'channelFile' - [string] full path to the channels.tsv file
%                   e.g.
%                   ~/BIDS_EXPORT/sub-01/ses-01/eeg/sub-01_ses-01_task-GoNogo_channels.tsv
%  'elecFile'    - [string] full path to the electrodes.tsv file
%                  e.g.
%                  ~/BIDS_EXPORT/sub-01/ses-01/eeg/sub-01_ses-01_task-GoNogo_electrodes.tsv
%
%  'coordFiles'  - [optional cell array] paths to coordsystem.json files.
%                  Without a frame, electrode coordinates are used as given.
%
% Outputs:
%
%   EEG         - [struct] the EEG structure with channel info imported
%
%   channelData - [cell array] imported data from channels.tsv
%
%   elecData    - [cell array] imported data from electrodes.tsv
%
% Authors: Dung Truong, Arnaud Delorme, 2022

function [EEG, channelData, elecData] = bids_importchanlocs(EEG, channelFile, elecFile, coordFiles)
    if nargin < 4, coordFiles = {}; end
    channelData = bids_loadfile(channelFile, '');
    elecData    = bids_loadfile(elecFile, '');
    if isfield(EEG, 'chanlocs')
        chanlocs = EEG.chanlocs;
    else
        chanlocs = [];
    end
    if isempty(channelData) && isempty(elecData)
        return
    end
    % channels.tsv: name, type and units are the first three columns (BIDS);
    % optional columns such as status and reference come in any order, so they
    % are found by their header. Reading status from column 4 put low_cutoff
    % values into chanlocs.status on iEEG datasets (e.g. OpenNeuro ds004696, ds004080).
    colStatus = []; colStatusDesc = []; colRef = [];
    if size(channelData,2) > 1
        colStatus     = find(strcmpi(channelData(1,:), 'status'), 1);
        colStatusDesc = find(strcmpi(channelData(1,:), 'status_description'), 1);
        colRef        = find(strcmpi(channelData(1,:), 'reference'), 1);
    end
    for iChan = 2:size(channelData,1)
        if size(channelData,2) == 1
            fprintf('Warning: BIDS channel data missing tab characters\n')
            [chanlocs(iChan-1).labels ,toktmp] = strtok(channelData{iChan,1});
            [chanlocs(iChan-1).type   ,toktmp] = strtok(toktmp);
            [chanlocs(iChan-1).unit   ,toktmp] = strtok(toktmp);
        else
            % the fields below are all required
            chanlocs(iChan-1).labels = channelData{iChan,1};
            chanlocs(iChan-1).type   = channelData{iChan,2};
            chanlocs(iChan-1).unit   = channelData{iChan,3};
            if ~isempty(colStatus)
                chanlocs(iChan-1).status = channelData{iChan,colStatus};
            end
            if ~isempty(colStatusDesc)
                chanlocs(iChan-1).status_description = channelData{iChan,colStatusDesc};
            end
            if ~isempty(colRef)
                % blank, n/a or NaN (bids_loadfile turns a column of n/a into NaN): keep the existing reference
                refName = channelData{iChan,colRef};
                if ~isempty(refName) && ~(isnumeric(refName) && all(isnan(refName)))
                    refName = local_str(refName);
                    if ~isempty(refName) && ~strcmpi(refName, 'n/a')
                        chanlocs(iChan-1).ref = refName;
                    end
                end
            end
        end
    end

    % Match electrodes to channels.tsv, or to the recording when it is absent.
    % Assigning a reordered list or subset by position relabelled the data rows
    % (e.g. 27 of 30 contacts of sub-02 on OpenNeuro ds004696).
    if size(elecData,1) > 1
        isRAS = false;
        if ~isempty(coordFiles)
            % Read the frame without importing landmarks or head points (bidscoord off).
            if ischar(coordFiles), coordFiles = {coordFiles}; end
            systems = {};
            for iCoord = 1:numel(coordFiles)
                file = coordFiles{iCoord};
                if isempty(file), continue; end
                frame = bids_importjson(file, '_coordsystem.json');
                frame.space = local_space(file);
                systems{end+1} = frame;
            end
            coords = struct('coordsystems', {systems});
            isRAS = strcmp(bids_coordsystem_orientation(coords, local_space(elecFile)), 'RAS');
        end
        colCoordSys = find(strcmpi(elecData(1,:), 'coordinate_system'), 1); % EMG
        elecNames = cellfun(@local_str, elecData(2:end,1), 'UniformOutput', false);
        byName = false;
        if ~isempty(chanlocs) && isfield(chanlocs, 'labels')
            chanNames = cellfun(@local_str, {chanlocs.labels}, 'UniformOutput', false);
            nCommon = min(numel(chanNames), numel(elecNames));
            egiRef = numel(elecNames) == numel(chanNames)+1 && strcmpi(elecNames{end}, 'cz');
            if size(channelData,1) < 2 && ~egiRef
                % Compare the entire electrode list to catch extra rows. Even a
                % case difference needs name matching to keep the recording label.
                byName = ~isequal(chanNames(1:nCommon), elecNames');
            else
                % Keep positional extra rows for channels.tsv and the EGI reference.
                byName = ~isequal(lower(chanNames(1:nCommon)), lower(elecNames(1:nCommon)'));
            end
            if byName && ~any(ismember(lower(elecNames), lower(chanNames)))
                % no name in common (e.g. "EEG Fp1" vs "Fp1"): names cannot be
                % matched, so keep the positional assignment
                fprintf('Warning: no electrode name matches a channel name; electrodes assigned to channels by position\n');
                byName = false;
            end
        end
        nIgnored = 0;
        for iElec = 2:size(elecData,1)
            if byName
                iChan = find(strcmpi(chanNames, elecNames{iElec-1}), 1);
                if isempty(iChan), nIgnored = nIgnored + 1; continue; end
            else
                iChan = iElec - 1;
                chanlocs(iChan).labels = elecData{iElec,1};
            end
            x = elecData{iElec,2};
            y = elecData{iElec,3};
            if isRAS && isnumeric(x) && isnumeric(y)
                % File axes are right and anterior, EEGLAB uses anterior and left.
                chanlocs(iChan).X = y;
                chanlocs(iChan).Y = -x;
                % Let eeg_checkchanlocs rebuild angles from the new position.
                chanlocs(iChan).theta = [];
                chanlocs(iChan).radius = [];
                chanlocs(iChan).sph_theta = [];
                chanlocs(iChan).sph_phi = [];
                chanlocs(iChan).sph_radius = [];
            else
                chanlocs(iChan).X = x;
                chanlocs(iChan).Y = y;
            end
            chanlocs(iChan).Z = elecData{iElec,4};
            if ~isempty(colCoordSys) && ~isempty(elecData{iElec,colCoordSys}) && ~strcmpi(elecData{iElec,colCoordSys}, 'n/a')
                chanlocs(iChan).coordinate_system = elecData{iElec,colCoordSys};
            end
        end
        if byName
            fprintf('Electrode positions matched to channels by name (the electrodes file lists another order, a subset or extra electrodes)\n');
            if nIgnored > 0
                fprintf('%d electrode(s) in the electrodes file match no channel and were ignored\n', nIgnored);
            end
        end
    end

    if length(chanlocs) == EEG.nbchan+1 && isequal(lower(chanlocs(end).labels), 'cz') % EGI
        chanlocs(end).type = 'FID';
        [chanlocs(1:end-1).type] = deal('EEG');
    end
    [chanlocs,chaninfo] = eeg_checkchanlocs(chanlocs);

    if length(chanlocs) ~= EEG.nbchan
        warning('Different number of channels in channel location file and EEG file');
        % check if the difference is due to non EEG channels
        % list here https://bids-specification.readthedocs.io/en/stable/04-modality-specific-files/03-electroencephalography.html
        keep = {'EEG','EOG','HEOG','VEOG'}; % keep all eeg related channels
        tsv_eegchannels  = arrayfun(@(x) sum(strcmpi(x.type,keep)),chanlocs,'UniformOutput',true);
        tmpchanlocs = chanlocs; tmpchanlocs(tsv_eegchannels==0)=[]; % remove non eeg related channels
        chanlocs = tmpchanlocs; clear tmpchanlocs
    end

    if length(chanlocs) ~= EEG.nbchan
        if ~isempty(EEG.chanlocs)
            warning('channel location file and EEG file do not have the same number of channels - ignoring channel location BIDS files');
            chanlocs = EEG.chanlocs;
            chaninfo = EEG.chaninfo;
        else
            error('channel location file and EEG file do not have the same number of channels (and no channel location in the EEG file)');
        end
    end
    EEG.chanlocs = chanlocs;
    EEG.chaninfo = chaninfo;
end

function space = local_space(file)
    [~, filename] = fileparts(file);
    match = regexp(filename, '(?:^|_)space-([a-zA-Z0-9]+)_', 'tokens', 'once');
    if isempty(match), space = ''; else, space = match{1}; end
end

function s = local_str(x)
% channel name as trimmed text (with numeric fallback for existing chanlocs labels)
if ischar(x), s = strtrim(x); elseif isstring(x), s = strtrim(char(x)); else, s = num2str(x); end
end
