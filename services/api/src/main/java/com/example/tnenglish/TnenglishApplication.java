package com.example.tnenglish;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;

@SpringBootApplication
public class TnenglishApplication {

	public static void main(String[] args) {
		SpringApplication.run(TnenglishApplication.class, args);
	}
	@EventListener(ApplicationReadyEvent.class)
	public void onReady() {
		System.out.println();
		System.out.println("============================================================");
		System.out.println();
		System.out.println("        🚀 API SERVICE RUNNING AT: http://localhost:8081");
		System.out.println();
		System.out.println("============================================================");
		System.out.println();
	}

}
