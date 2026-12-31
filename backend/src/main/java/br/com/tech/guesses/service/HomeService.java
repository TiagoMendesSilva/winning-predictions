package br.com.tech.guesses.service;

import br.com.tech.guesses.dto.screen.home.HomeScreenFixtureResponse;
import br.com.tech.guesses.dto.screen.home.HomeScreenLeagueResponse;
import br.com.tech.guesses.entity.Fixture;
import br.com.tech.guesses.entity.League;
import br.com.tech.guesses.repository.FixtureRepository;
import br.com.tech.guesses.repository.LeagueRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

@RequiredArgsConstructor
@Service
public class HomeService {

    private final LeagueRepository leagueRepository;
    private final FixtureRepository fixtureRepository;

    private static final List<Long> HOME_LEAGUE_IDS = List.of(71L, 475L);

    @Transactional(readOnly = true)
    public List<HomeScreenLeagueResponse> findScreenHome() {
        List<League> leagues = leagueRepository.findByIdIn(HOME_LEAGUE_IDS);

        return HOME_LEAGUE_IDS.stream()
                .map(id -> leagues.stream()
                        .filter(league -> id.equals(league.getId()))
                        .findFirst())
                .flatMap(Optional::stream)
                .map(this::toResponse)
                .toList();
    }

    private HomeScreenLeagueResponse toResponse(League league) {
//        Optional<Fixture> nextFixture = fixtureRepository.findFirstByLeagueIdAndDateAfterOrderByDateAsc(league.getId(), LocalDateTime.now());
        Optional<Fixture> nextFixture = fixtureRepository.findFirstByLeagueIdOrderByDateAsc(league.getId());
        HomeScreenFixtureResponse fixtureResponse = null;

        if(nextFixture.isPresent()) {
            Fixture fixture = nextFixture.get();
            fixtureResponse = HomeScreenFixtureResponse.builder()
                    .id(fixture.getId())
                    .date(fixture.getDate())
                    .homeTeamId(fixture.getHomeTeam().getId())
                    .homeTeam(fixture.getHomeTeam().getName())
                    .homeTeamLogo(fixture.getHomeTeam().getLogo())
                    .awayTeamId(fixture.getAwayTeam().getId())
                    .awayTeam(fixture.getAwayTeam().getName())
                    .awayTeamLogo(fixture.getAwayTeam().getLogo())
            .build();
        }

        return HomeScreenLeagueResponse.builder()
                .id(league.getId())
                .name(league.getName())
                .country(league.getCountry())
                //.logo(league.getLogoUrl())
                .nextFixture(fixtureResponse)
        .build();
    }
}
