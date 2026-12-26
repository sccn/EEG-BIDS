function test_bids_importeventfile
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    file = fullfile(folder, 'test_events.tsv');
    header = 'onset\tduration\ttrial_type\n';
    EEG = eeg_emptyset;
    EEG.nbchan = 1;
    EEG.srate = 100;
    EEG.pnts = 100;
    EEG.trials = 3;
    EEG.xmin = 0;
    EEG.xmax = 0.99;
    EEG.data = zeros(1, EEG.pnts, EEG.trials);

    % 1, last sample of the first and last trials
    checkImport(EEG, file, [header '0.99\t0\tX\n2.99\t0\tX\n'], [100 300], [1 3]);
    % 2, first and middle samples
    checkImport(EEG, file, [header '0\t0\tX\n1\t0\tX\n1.985\t0\tX\n'], [1 101 199.5], [1 2 2]);
    % 3, rounded onsets on either side of a trial boundary
    checkImport(EEG, file, [header '0.994\t0\tX\n0.996\t0\tX\n1.996\t0\tX\n'], ...
        [100.4 100.6 200.6], [1 2 3]);
    % 4, nearest sample after the recording
    checkImport(EEG, file, [header '2.99\t0\tX\n2.996\t0\tX\n3.5\t0\tX\n'], 300, 3);
    % 5, explicit epochs override the onset
    checkImport(EEG, file, ['onset\tduration\ttrial_type\tepoch\n' ...
        '0\t0\tX\t3\n1.5\t0\tX\t1\n'], [151 1], [1 3]);
    % 6, continuous recording
    EEG.trials = 1;
    EEG.data = EEG.data(:,:,1);
    checkImport(EEG, file, [header '0\t0\tX\n0.99\t0\tX\n'], [1 100], []);
    disp('test_bids_importeventfile: 6 cases passed');
end

function checkImport(EEG, file, contents, latencies, epochs)
    fid = fopen(file, 'wt');
    fprintf(fid, contents);
    fclose(fid);
    EEG = bids_importeventfile(EEG, file, 'eventtype', 'trial_type');
    assert(numel(EEG.event) == numel(latencies));
    assert(all(abs([EEG.event.latency] - latencies) < 1e-9));
    if EEG.trials == 1
        assert(~isfield(EEG.event, 'epoch'));
    else
        assert(isequal([EEG.event.epoch], epochs));
    end
end
