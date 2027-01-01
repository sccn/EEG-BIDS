function test_pop_exportbids_noevents
% Export recordings when event metadata was not imported.
    sample = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
    EEG = pop_select(eeg_checkset(EEG), 'channel', [3 4], 'point', [1 512]);
    assert(~isempty(EEG.event));
    checkExport(EEG, false);
    checkExport(EEG, true);
    EEG.event = [];
    checkExport(eeg_checkset(EEG), false);
end

function checkExport(EEG, legacy)
    folder = tempname;
    root = fullfile(folder, 'source');
    eegDir = fullfile(root, 'sub-01', 'eeg');
    mkdir(eegDir);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    filename = 'sub-01_task-rest_eeg.set';
    pop_saveset(EEG, 'filename', filename, 'filepath', eegDir);
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
    writeText(fullfile(root, 'participants.tsv'), sprintf('participant_id\nsub-01\n'));
    writeText(fullfile(root, 'participants.json'), '{"participant_id":{"Description":"Subject"}}');
    writeText(fullfile(eegDir, 'sub-01_task-rest_eeg.json'), '{"TaskName":"rest","PowerLineFrequency":50}');
    writeText(fullfile(eegDir, 'sub-01_task-rest_events.tsv'), sprintf('onset\tduration\ttrial_type\n0\t0\tignored\n'));
    writeText(fullfile(eegDir, 'sub-01_task-rest_events.json'), '{"trial_type":{"Description":"Condition"}}');

    [S, A] = pop_importbids(root, 'outputdir', fullfile(folder, 'import'), ...
        'bidstask', 'rest', 'bidsevent', 'off', 'bidschanloc', 'off');
    % Work around #288 until export skips these internal fields.
    for field = {'scannedElectrodes', 'sourcefile'}
        if isfield(A(1).BIDS, field{1})
            A(1).BIDS = rmfield(A(1).BIDS, field{1});
        end
    end
    if legacy
        A.BIDS.eInfo = [];
        A.BIDS.eInfoDesc = [];
    end
    out = fullfile(folder, 'export');
    pop_exportbids(S, A, 'targetdir', out);
    if ~legacy
        assert(iscell(A.BIDS.eInfo) && isempty(A.BIDS.eInfo));
        assert(isstruct(A.BIDS.eInfoDesc) && isempty(A.BIDS.eInfoDesc));
    end
    dest = fullfile(out, 'sub-01', 'eeg');
    disk = pop_loadset('filename', filename, 'filepath', dest);
    assert(isequal(disk.data, EEG.data));
    assert(disk.srate == EEG.srate);
    assert(startsWith(strtrim(fileread(fullfile(out, 'task-rest_events.json'))), '{'));
    events = fullfile(dest, 'sub-01_task-rest_events.tsv');
    if isempty(EEG.event)
        assert(~isfile(events));
    else
        rows = splitlines(strtrim(fileread(events)));
        assert(numel(rows) - 1 == numel(EEG.event));

        custom = fullfile(folder, 'custom');
        desc.onset.Description = 'Custom event onset';
        [~, exported] = pop_exportbids(S, A, 'targetdir', custom, ...
            'eInfo', {'onset' 'latency'; 'mycode' 'type'}, 'eInfoDesc', desc);
        meta = jsondecode(fileread(fullfile(custom, 'task-rest_events.json')));
        assert(strcmp(meta.onset.Description, desc.onset.Description));
        file = fullfile(custom, 'sub-01', 'eeg', 'sub-01_task-rest_events.tsv');
        values = split(splitlines(strip(string(fileread(file)))), char(9));
        code = values(1, :) == "mycode";
        assert(sum(code) == 1);
        assert(isequal(values(2:end, code), string({EEG.event.type})'));
        assert(isequal(exported.BIDS.eInfo, A.BIDS.eInfo));
        assert(isequal(exported.BIDS.eInfoDesc, A.BIDS.eInfoDesc));
    end
    fprintf('PASS legacy=%d events=%d\n', legacy, numel(EEG.event));
end

function writeText(file, contents)
    fid = fopen(file, 'wt');
    fprintf(fid, '%s', contents);
    fclose(fid);
end
