function test_pop_importbids_sidecars
    folder = tempname;
    root = fullfile(folder, 'ds');
    eegDir = fullfile(root, 'sub-01', 'eeg');
    mkdir(eegDir);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    writelines('{"Name":"x","BIDSVersion":"1.9.0","DatasetType":"derivative"}', fullfile(root, 'dataset_description.json'));
    writelines(["participant_id" "sub-01"], fullfile(root, 'participants.tsv'));
    EEG = pop_loadset('eeglab_data.set');
    assert(EEG.srate == 128);
    pop_saveset(EEG, 'filename', 'sub-01_task-x_desc-cleaned_eeg.set', 'filepath', eegDir);

    shared = fullfile(eegDir, 'sub-01_task-x');
    alpha = [shared '_desc-alpha'];
    exact = [shared '_desc-cleaned'];
    embedded = readEvents(root);
    assert(numel(embedded) == 154);

    writeEvent(shared, 1, 'SHARED');
    writeEvent(alpha, 4, 'ALPHA');
    checkEvent(readEvents(root), 'SHARED', 129);
    checkEmbedded(readEvents(root, 'bidsevent', 'off'), embedded);

    movefile([alpha '_events.tsv'], [shared '_desc-clean_events.tsv']);
    checkEvent(readEvents(root), 'SHARED', 129);
    delete([shared '_desc-clean_events.tsv']);
    checkEvent(readEvents(root), 'SHARED', 129);

    writeEvent(alpha, 4, 'ALPHA');
    writeEvent(exact, 2, 'CLEANED');
    checkEvent(readEvents(root), 'CLEANED', 257);
    delete([exact '_events.tsv']);
    delete([shared '_events.tsv']);
    checkEmbedded(readEvents(root), embedded);

    writeEvent(fullfile(root, 'task-x'), 1, 'SHARED');
    checkEvent(readEvents(root), 'SHARED', 129);

    % A nearer match wins even over a more specific parent file.
    writeEvent(fullfile(root, 'sub-01_task-x_desc-cleaned'), 2, 'CLEANED');
    writeEvent(shared, 1, 'SHARED');
    writeEvent(fullfile(eegDir, 'sub-01'), 3, 'SUBJECT');
    checkEvent(readEvents(root), 'SHARED', 129);

    % Check the selected metadata directly, before channel location conversion.
    writelines('{"trial_type":{"Description":"SHARED"}}', [shared '_events.json']);
    writelines('{"trial_type":{"Description":"ALPHA"}}', [alpha '_events.json']);
    writelines(sprintf('name\tx\ty\tz\nFPz\t11\t0\t0'), [shared '_electrodes.tsv']);
    writelines(sprintf('name\tx\ty\tz\nFPz\t41\t0\t0'), [alpha '_electrodes.tsv']);
    header = sprintf('name\ttype\tunits\tstatus');
    labels = string({EEG.chanlocs.labels});
    writelines([header compose("%s\tEEG\tuV\tgood", labels)], [shared '_channels.tsv']);
    writelines([header compose("%s\tEEG\tuV\tbad", labels)], [alpha '_channels.tsv']);
    [events, data] = readEvents(root, 'bidschanloc', 'off');
    checkEvent(events, 'SHARED', 129);
    assert(strcmp(data.eventdesc.trial_type.Description, 'SHARED'));
    assert(data.elecinfo{2,2} == 11);
    assert(strcmp(data.chaninfo{2,4}, 'good'));

    delete([alpha '_electrodes.tsv']);
    electrodes = [shared '_electrodes.tsv'];
    for label = ["space-CapTrak" "acq-polhemus"]
        target = fullfile(eegDir, "sub-01_" + label + "_electrodes.tsv");
        movefile(electrodes, target);
        electrodes = target;
        [events, data] = readEvents(root, 'bidschanloc', 'off');
        checkEvent(events, 'SHARED', 129);
        assert(~isempty(data.elecinfo) && data.elecinfo{2,2} == 11, 'Missing coordinates for %s', label);
    end
    checkCoordsystems(EEG, folder);
    disp('test_pop_importbids_sidecars: 22 imports passed');
end

function checkCoordsystems(EEG, folder)
    % CapTrak positions are rotated on import, CTF positions are not.
    captrak = [5 -11 7];
    ctf = [11 5 7];

    % Two recordings, each with its own electrodes and coordsystem files.
    [root, eegDir] = newDataset(EEG, folder, 'pair', ["task-x_acq-a" "task-x_acq-b"]);
    writeElectrodes(fullfile(eegDir, 'sub-01_acq-a'));
    writeElectrodes(fullfile(eegDir, 'sub-01_acq-b'));
    writeCoordsystem(fullfile(eegDir, 'sub-01_acq-a'), 'CTF');
    writeCoordsystem(fullfile(eegDir, 'sub-01_acq-b'), 'CapTrak');
    checkPositions(root, {ctf captrak}, {'CTF' 'CapTrak'});

    % The coordsystem follows the digitization chosen for the electrodes.
    [root, eegDir] = newDataset(EEG, folder, 'digitizer', "task-x");
    writeElectrodes(fullfile(eegDir, 'sub-01_acq-polhemus'));
    writeCoordsystem(fullfile(eegDir, 'sub-01_acq-other'), 'CTF');
    writeCoordsystem(fullfile(eegDir, 'sub-01_acq-polhemus'), 'CapTrak');
    checkPositions(root, {captrak}, {'CapTrak'});

    % A file of another task does not hide the shared file of a parent folder.
    [root, eegDir] = newDataset(EEG, folder, 'parent', "task-x");
    writeElectrodes(fullfile(eegDir, 'sub-01'));
    writeCoordsystem(fullfile(eegDir, 'sub-01_task-y'), 'CTF');
    writeCoordsystem(fullfile(root, 'sub-01', 'sub-01'), 'CapTrak');
    checkPositions(root, {captrak}, {'CapTrak'});

    % The space of the electrodes can be described in a parent folder.
    [root, eegDir] = newDataset(EEG, folder, 'space', "task-x");
    writeElectrodes(fullfile(eegDir, 'sub-01_space-CapTrak'));
    writeCoordsystem(fullfile(eegDir, 'sub-01_space-CTF'), 'CTF');
    writeCoordsystem(fullfile(root, 'space-CapTrak'), 'CapTrak');
    checkPositions(root, {captrak}, {{'CTF' 'CapTrak'}});

    % An unlabelled file wins over an acq label that nothing else carries.
    [root, eegDir] = newDataset(EEG, folder, 'unlabelled', "task-x");
    writeElectrodes(fullfile(eegDir, 'sub-01'));
    writeCoordsystem(fullfile(eegDir, 'sub-01_acq-other'), 'CTF');
    writeCoordsystem(fullfile(eegDir, 'sub-01'), 'CapTrak');
    checkPositions(root, {captrak}, {'CapTrak'});

    % Shared electrodes take priority over another digitization, even for the same task.
    otherRows = sprintf('name\tx\ty\tz\nFPz\t41\t5\t7');
    for stem = ["sub-01_task-x_acq-other" "sub-01_acq-other"]
        other = fullfile(eegDir, stem + "_electrodes.tsv");
        writelines(otherRows, other);
        checkPositions(root, {captrak}, {'CapTrak'});
        delete(other);
    end

    % Matching both task and run must not override the shared coordinate frame.
    [root, eegDir] = newDataset(EEG, folder, 'run', "task-x_run-1");
    writeElectrodes(fullfile(eegDir, 'sub-01'));
    writeCoordsystem(fullfile(eegDir, 'sub-01'), 'CapTrak');
    other = fullfile(eegDir, 'sub-01_task-x_acq-other_run-1');
    writeCoordsystem(other, 'CTF');
    checkPositions(root, {captrak}, {'CapTrak'});
    writelines(otherRows, [other '_electrodes.tsv']);
    checkPositions(root, {captrak}, {'CapTrak'});

    % Each recording is scaled by the unit of its own coordsystem file.
    [root, eegDir] = newDataset(EEG, folder, 'units', ["task-x_acq-a" "task-x_acq-b"]);
    writelines(sprintf('name\tx\ty\tz\nFPz\t0.011\t0.005\t0.007'), fullfile(eegDir, 'sub-01_acq-a_electrodes.tsv'));
    writeElectrodes(fullfile(eegDir, 'sub-01_acq-b'));
    writelines('{"EEGCoordinateSystem":"CTF","EEGCoordinateUnits":"m"}', fullfile(eegDir, 'sub-01_acq-a_coordsystem.json'));
    writeCoordsystem(fullfile(eegDir, 'sub-01_acq-b'), 'CTF');
    checkPositions(root, {ctf ctf}, {'CTF' 'CTF'});
end

function [root, eegDir] = newDataset(EEG, folder, name, recordings)
    root = fullfile(folder, name);
    eegDir = fullfile(root, 'sub-01', 'eeg');
    mkdir(eegDir);
    writelines('{"Name":"x","BIDSVersion":"1.9.0"}', fullfile(root, 'dataset_description.json'));
    writelines(["participant_id" "sub-01"], fullfile(root, 'participants.tsv'));
    for recording = recordings
        pop_saveset(EEG, 'filename', char("sub-01_" + recording + "_eeg.set"), 'filepath', eegDir);
    end
end

function writeElectrodes(stem)
    writelines(sprintf('name\tx\ty\tz\nFPz\t11\t5\t7'), [stem '_electrodes.tsv']);
end

function writeCoordsystem(stem, name)
    writelines(jsonencode(struct('EEGCoordinateSystem', name, 'EEGCoordinateUnits', 'mm')), [stem '_coordsystem.json']);
end

function checkPositions(root, positions, systems)
    [S, A] = pop_importbids(root, 'bidsevent', 'off', 'outputdir', tempname(fileparts(root)));
    assert(isempty(S.etc.bidsimportinfo.faileddatasets));
    assert(numel(A) == numel(positions));
    for i = 1:numel(A)
        loc = A(i).chanlocs(strcmpi({A(i).chanlocs.labels}, 'FPz'));
        actual = [loc.X loc.Y loc.Z];
        assert(max(abs(actual - positions{i})) < 1e-6, '%s, recording %d: expected %s, got %s', ...
            root, i, mat2str(positions{i}), mat2str(actual));
        info = A(i).chaninfo.BIDS;
        if isfield(info, 'coordsystems')
            names = cellfun(@(x) x.space, info.coordsystems, 'UniformOutput', false);
        else
            names = info.EEGCoordinateSystem;
        end
        assert(isequal(names, systems{i}), '%s, recording %d: wrong coordinate system metadata', root, i);
    end
end

function writeEvent(stem, onset, type)
    writelines(sprintf('onset\tduration\ttrial_type\n%d\t0\t%s', onset, type), [stem '_events.tsv']);
end

function [events, data] = readEvents(root, varargin)
    [S, A, B] = pop_importbids(root, 'eventtype', 'trial_type', 'outputdir', tempname(fileparts(root)), varargin{:});
    assert(isempty(S.etc.bidsimportinfo.faileddatasets));
    assert(numel(A) == 1);
    events = A.event;
    data = B.data(1);
end

function checkEvent(events, type, latency)
    assert(numel(events) == 1);
    assert(strcmp(events.type, type) && events.latency == latency, ...
        'Expected %s at %d, got %s at %d', type, latency, events.type, events.latency);
end

function checkEmbedded(events, embedded)
    assert(isequal({events.type}, {embedded.type}));
    assert(isequal([events.latency], [embedded.latency]));
end
