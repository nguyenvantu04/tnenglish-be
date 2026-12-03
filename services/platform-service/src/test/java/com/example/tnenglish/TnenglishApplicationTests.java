package com.example.tnenglish;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

@SpringBootTest(properties = {
		"spring.datasource.url=jdbc:h2:mem:tnenglish_test;MODE=MSSQLServer;DB_CLOSE_DELAY=-1;DATABASE_TO_UPPER=false",
		"spring.datasource.driver-class-name=org.h2.Driver",
		"spring.datasource.username=sa",
		"spring.datasource.password=",
		"spring.jpa.hibernate.ddl-auto=create-drop",
		"jwt.secret-key=test-secret-key-test-secret-key-test-secret-key-test-secret-key",
		"app.admin.email=admin@test.local",
		"app.admin.password=admin-password",
		"app.init-admin.enabled=false"
})
class TnenglishApplicationTests {

	@Test
	void contextLoads() {
	}

}
