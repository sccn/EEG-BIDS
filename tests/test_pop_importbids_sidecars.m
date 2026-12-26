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
    disp('test_pop_importbids_sidecars: 12 imports passed');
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
