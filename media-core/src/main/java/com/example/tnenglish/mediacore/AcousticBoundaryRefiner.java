package com.example.tnenglish.mediacore;

import java.util.ArrayList;
import java.util.List;

/** Final content-aware pass shared by both import paths, after any module-specific splitting.
 * Searches only between aligned content anchors; never fixes a bad anchor by unlimited padding.
 * No trustworthy pause => leave editable bounds and let AudioBoundaryQuality request review.
 */
public final class AcousticBoundaryRefiner {
    private AcousticBoundaryRefiner() {}

    public static List<MediaSentence> refine(List<MediaSentence> input, float[] pcm) {
        List<MediaSentence> out = new ArrayList<>(input);
        if (pcm == null || pcm.length < 640) return out;
        for (int i=0; i<input.size(); i++) {
            MediaSentence left=out.get(i);
            Double last=lastWord(left);
            if (last == null) continue;
            boolean finalSentence=i+1==out.size();
            MediaSentence right=finalSentence ? null : out.get(i+1);
            Double next=right == null ? pcm.length/16000.0 : firstWord(right);
            if (next == null || next <= last || next-last > 3.0) continue;
            double from=Math.max(last, left.endTime()-.25);
            double to=Math.min(next-.02,left.endTime()+1.2);
            if (finalSentence) to=Math.min(next,left.endTime()+.8);
            var quiet=SilenceSnapper.quietBetween(pcm,from,to,left.endTime());
            if (quiet == null) continue;
            double length=quiet.end()-quiet.start();
            double end=round(quiet.start()+Math.min(.06,length*.35));
            if (end < last || end >= next || end <= left.startTime()) continue;
            out.set(i,copy(left,left.startTime(),end));
            if (right != null) {
                double start=round(quiet.end()-Math.min(.08,length*.35));
                if (start >= end && start <= next && start < right.endTime()) out.set(i+1,copy(right,start,right.endTime()));
            }
        }
        return List.copyOf(out);
    }
    private static MediaSentence copy(MediaSentence s,double start,double end) {
        return new MediaSentence(s.orderIndex(),start,end,s.transcript(),s.wordTimings());
    }
    private static Double lastWord(MediaSentence s) {
        if (s.wordTimings()==null || s.wordTimings().isEmpty()) return null;
        return s.wordTimings().getLast().end();
    }
    private static Double firstWord(MediaSentence s) {
        if (s.wordTimings()==null || s.wordTimings().isEmpty()) return null;
        return s.wordTimings().getFirst().start();
    }
    private static double round(double value) { return Math.round(value*1000d)/1000d; }
}
