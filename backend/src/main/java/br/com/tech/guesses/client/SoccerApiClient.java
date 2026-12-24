package br.com.tech.guesses.client;

import br.com.tech.guesses.dto.fixture.FixtureApiSoccerResponse;
import br.com.tech.guesses.dto.league.LeagueApiSoccerResponse;
import br.com.tech.guesses.dto.ShieldApiSoccerResponse;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.ArrayList;
import java.util.List;

@RequiredArgsConstructor
@Component
public class SoccerApiClient {

    private final HttpClient httpClient;
    private final ObjectMapper objectMapper;

    @Value("${football.api.url}")
    private String apiFootballUrl;

    @Value("${football.api.key}")
    private String apiFootballKey;


    public LeagueApiSoccerResponse fetchAll(Long leagueId, Integer season) throws IOException, InterruptedException {
        List<String> params = new ArrayList<>();
        if (leagueId != null) {
            params.add("id=" + leagueId);
        }
        if (season != null) {
            params.add("season=" + season);
        }

        String uri = apiFootballUrl + "/leagues";
        if (!params.isEmpty()) {
            uri += "?" + String.join("&", params);
        }

        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(uri))
                .header("x-apisports-key", apiFootballKey)
                .header("Accept", "application/json")
                .GET()
                .build();

        HttpResponse<String> response =
                httpClient.send(request, HttpResponse.BodyHandlers.ofString());

        return objectMapper.readValue(
                response.body(),
                LeagueApiSoccerResponse.class
        );
    }

    public ShieldApiSoccerResponse fetchShieldAll() throws IOException, InterruptedException {
        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(apiFootballUrl + "/countries"))
                .header("x-apisports-key", apiFootballKey)
                .header("Accept", "application/json")
                .GET()
                .build();

        HttpResponse<String> response =
                httpClient.send(request, HttpResponse.BodyHandlers.ofString());

        return objectMapper.readValue(
                response.body(),
                ShieldApiSoccerResponse.class
        );
    }

    public FixtureApiSoccerResponse fetchFixtures(Long leagueId, Integer season, String status) throws IOException, InterruptedException {
        List<String> params = new ArrayList<>();
        if (leagueId != null) {
            params.add("league=" + leagueId);
        }
        if (season != null) {
            params.add("season=" + season);
        }
        if (status != null && !status.isBlank()) {
            params.add("status=" + status.trim());
        }

        String uri = apiFootballUrl + "/fixtures";
        if (!params.isEmpty()) {
            uri += "?" + String.join("&", params);
        }

        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(uri))
                .header("x-apisports-key", apiFootballKey)
                .header("Accept", "application/json")
                .GET()
                .build();

        HttpResponse<String> response =
                httpClient.send(request, HttpResponse.BodyHandlers.ofString());

        return objectMapper.readValue(
                response.body(),
                FixtureApiSoccerResponse.class
        );

    }
}
