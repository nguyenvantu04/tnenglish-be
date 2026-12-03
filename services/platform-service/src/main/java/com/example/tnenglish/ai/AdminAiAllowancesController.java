package com.example.tnenglish.ai;

import org.springframework.http.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.util.Map;

@RestController
@RequestMapping("/admin/ai-allowances")
@PreAuthorize("hasRole('ADMIN')")
public class AdminAiAllowancesController {
    private final AiAllowanceService service;
    public AdminAiAllowancesController(AiAllowanceService service){this.service=service;}
    @GetMapping public ResponseEntity<?> list(){return ok(Map.of("policies",service.policies(),"history",service.history(null)));}
    @GetMapping("/users/{id}") public ResponseEntity<?> user(@PathVariable String id){return ok(service.user(id));}
    @PutMapping("/policies") public ResponseEntity<?> policy(@RequestBody AiAllowanceService.PolicyChange request,Authentication auth){service.policy(request,auth.getName());return ok(Map.of("saved",true));}
    @PutMapping("/users/{id}") public ResponseEntity<?> adjust(@PathVariable String id,@RequestBody AiAllowanceService.Adjustment request,Authentication auth){service.adjust(id,request,auth.getName());return ok(Map.of("saved",true));}
    private static ResponseEntity<?> ok(Object body){return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);}
    @ExceptionHandler(ResponseStatusException.class) ResponseEntity<?> failure(ResponseStatusException error){return ResponseEntity.status(error.getStatusCode()).cacheControl(CacheControl.noStore()).body(Map.of("code",error.getReason()==null?"AI_ALLOWANCE_UNAVAILABLE":error.getReason()));}
    @ExceptionHandler(org.springframework.dao.DataAccessException.class) ResponseEntity<?> storage(){return ResponseEntity.status(503).cacheControl(CacheControl.noStore()).body(Map.of("code","AI_ALLOWANCE_UNAVAILABLE"));}
}
