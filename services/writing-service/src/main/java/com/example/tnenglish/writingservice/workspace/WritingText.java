package com.example.tnenglish.writingservice.workspace;
import java.util.*;
import java.util.regex.Pattern;
import com.example.tnenglish.writingservice.web.WritingFailure;
import com.example.tnenglish.writingservice.web.WritingModels.Segment;
public final class WritingText {
 private WritingText(){}
 // URLs/emails count once; letters/numbers with internal apostrophes/hyphens count once.
 private static final Pattern WORD=Pattern.compile("https?://[^\\s]+|[\\p{L}\\p{N}._%+-]+@[\\p{L}\\p{N}.-]+\\.[\\p{L}]{2,}|[\\p{L}\\p{N}]+(?:['’\\-][\\p{L}\\p{N}]+)*");
 public static String normalize(String text){if(text==null)throw new WritingFailure(400,"WRITING_REQUEST_INVALID");String value=text.replace("\r\n","\n").replace('\r','\n');if(value.indexOf(0)>=0)throw new WritingFailure(422,"WRITING_REQUEST_INVALID");if(value.length()>10000||count(value)>1000)throw new WritingFailure(422,"WRITING_TEXT_TOO_LONG");return value;}
 public static int count(String value){return (int)WORD.matcher(value).results().count();}
 public static void assessable(String value){long letters=WORD.matcher(value).results().filter(m->m.group().codePoints().anyMatch(Character::isLetter)).count();if(letters<5||value.strip().length()<20)throw new WritingFailure(422,"WRITING_TEXT_TOO_SHORT");}
 public static List<Segment> segments(String value){var result=new ArrayList<Segment>();int start=0,n=1;for(int i=0;i<=value.length();i++){if(i==value.length()||value.charAt(i)=='\n'){if(i>start)result.add(new Segment("p"+n++,value.substring(start,i),start,i));start=i+1;}}return result;}
}
